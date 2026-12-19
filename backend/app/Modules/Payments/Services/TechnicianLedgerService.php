<?php

namespace App\Modules\Payments\Services;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Models\TechnicianLedgerEntry;
use App\Models\TechnicianPayoutRequest;
use App\Models\TechnicianProfile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class TechnicianLedgerService
{
    /**
     * Hitung komisi platform menggunakan basis points integer (tanpa floating-point).
     *
     * @return array{rate_bps: int, base: string, base_amount: int, commission_amount: int, net_amount: int}
     */
    public function calculateCommission(BookingInvoice $invoice, BookingPayment $payment): array
    {
        $rateBps = max(0, min(10000, (int) config('payments.commission.rate_bps', 1500)));
        $base = (string) config('payments.commission.base', 'invoice_total');
        $paidAmount = max(0, (int) $payment->amount);

        $baseAmount = $base === 'service_only'
            ? min(max(0, (int) $invoice->base_service_fee), $paidAmount)
            : $paidAmount;

        $commissionAmount = $rateBps > 0 && $baseAmount > 0
            ? intdiv(($baseAmount * $rateBps) + 5000, 10000)
            : 0;

        $commissionAmount = max(0, min($commissionAmount, $paidAmount));

        return [
            'rate_bps' => $rateBps,
            'base' => $base === 'service_only' ? 'service_only' : 'invoice_total',
            'base_amount' => $baseAmount,
            'commission_amount' => $commissionAmount,
            'net_amount' => $paidAmount - $commissionAmount,
        ];
    }

    /**
     * Catat kredit pendapatan bersih (gateway) atau debit komisi platform (cash) saat pembayaran lunas.
     * Idempoten melalui idempotency_key "payment:{id}:settled".
     */
    public function recordPaymentSettled(
        BookingPayment $payment,
        ?string $actorType = null,
        ?int $actorId = null,
    ): ?TechnicianLedgerEntry {
        $payment->loadMissing(['booking', 'invoice']);
        $booking = $payment->booking;
        $invoice = $payment->invoice;

        if (! $booking instanceof Booking || ! $invoice instanceof BookingInvoice) {
            return null;
        }

        $technicianProfileId = (int) ($booking->technician_profile_id ?? 0);
        if ($technicianProfileId <= 0) {
            return null;
        }

        $idempotencyKey = "payment:{$payment->id}:settled";

        return DB::transaction(function () use (
            $payment,
            $booking,
            $invoice,
            $technicianProfileId,
            $idempotencyKey,
            $actorType,
            $actorId,
        ): ?TechnicianLedgerEntry {
            /** @var TechnicianProfile $profile */
            $profile = TechnicianProfile::query()
                ->whereKey($technicianProfileId)
                ->lockForUpdate()
                ->firstOrFail();

            $existing = TechnicianLedgerEntry::query()
                ->where('idempotency_key', $idempotencyKey)
                ->first();

            if ($existing !== null) {
                return $existing;
            }

            $calc = $this->calculateCommission($invoice, $payment);
            $paidAmount = (int) $payment->amount;

            if ($payment->method === 'cash') {
                $deltaAmount = -$calc['commission_amount'];
                $entryType = 'commission_debit';
                $direction = 'debit';
                $description = sprintf(
                    'Komisi platform (%s%%) pesanan tunai %s',
                    $this->formatRatePercent($calc['rate_bps']),
                    $booking->booking_code,
                );
            } else {
                $deltaAmount = $calc['net_amount'];
                $entryType = 'earning_credit';
                $direction = 'credit';
                $description = sprintf(
                    'Pendapatan bersih pesanan online %s (komisi %s%%)',
                    $booking->booking_code,
                    $this->formatRatePercent($calc['rate_bps']),
                );
            }

            if ($deltaAmount === 0) {
                return null;
            }

            $balanceBefore = $this->sumBalanceLocked($profile->id);

            return TechnicianLedgerEntry::query()->create([
                'public_id' => Str::uuid()->toString(),
                'technician_profile_id' => $profile->id,
                'booking_id' => $booking->id,
                'booking_invoice_id' => $invoice->id,
                'booking_payment_id' => $payment->id,
                'entry_type' => $entryType,
                'direction' => $direction,
                'gross_amount' => $paidAmount,
                'commission_rate_bps' => $calc['rate_bps'],
                'commission_amount' => $calc['commission_amount'],
                'delta_amount' => $deltaAmount,
                'balance_after' => $balanceBefore + $deltaAmount,
                'currency' => (string) ($payment->currency ?: 'IDR'),
                'idempotency_key' => $idempotencyKey,
                'description' => $description,
                'metadata' => [
                    'payment_method' => $payment->method,
                    'provider' => $payment->provider,
                    'commission_base' => $calc['base'],
                    'commission_base_amount' => $calc['base_amount'],
                    'invoice_number' => $invoice->invoice_number,
                    'booking_code' => $booking->booking_code,
                ],
                'created_by_type' => $actorType,
                'created_by_id' => $actorId,
                'created_at' => now(),
            ]);
        });
    }

    /**
     * Balik entri ledger ketika pembayaran yang sudah settled berubah menjadi refunded.
     */
    public function recordPaymentRefunded(
        BookingPayment $payment,
        ?string $actorType = null,
        ?int $actorId = null,
    ): ?TechnicianLedgerEntry {
        $settledKey = "payment:{$payment->id}:settled";
        $refundKey = "payment:{$payment->id}:refund";

        return DB::transaction(function () use ($payment, $settledKey, $refundKey, $actorType, $actorId): ?TechnicianLedgerEntry {
            $original = TechnicianLedgerEntry::query()
                ->where('idempotency_key', $settledKey)
                ->first();

            if ($original === null) {
                return null;
            }

            /** @var TechnicianProfile $profile */
            $profile = TechnicianProfile::query()
                ->whereKey($original->technician_profile_id)
                ->lockForUpdate()
                ->firstOrFail();

            $existingRefund = TechnicianLedgerEntry::query()
                ->where('idempotency_key', $refundKey)
                ->first();

            if ($existingRefund !== null) {
                return $existingRefund;
            }

            $reversalDelta = -$original->delta_amount;
            $direction = $reversalDelta > 0 ? 'credit' : 'debit';
            $balanceBefore = $this->sumBalanceLocked($profile->id);

            return TechnicianLedgerEntry::query()->create([
                'public_id' => Str::uuid()->toString(),
                'technician_profile_id' => $profile->id,
                'booking_id' => $original->booking_id,
                'booking_invoice_id' => $original->booking_invoice_id,
                'booking_payment_id' => $payment->id,
                'entry_type' => 'refund_reversal',
                'direction' => $direction,
                'gross_amount' => $original->gross_amount,
                'commission_rate_bps' => $original->commission_rate_bps,
                'commission_amount' => $original->commission_amount,
                'delta_amount' => $reversalDelta,
                'balance_after' => $balanceBefore + $reversalDelta,
                'currency' => $original->currency,
                'idempotency_key' => $refundKey,
                'description' => 'Pembalikan ledger akibat refund pembayaran '.$payment->external_order_id,
                'metadata' => [
                    'reverses_entry_public_id' => $original->public_id,
                    'reverses_entry_type' => $original->entry_type,
                    'payment_method' => $payment->method,
                ],
                'created_by_type' => $actorType,
                'created_by_id' => $actorId,
                'created_at' => now(),
            ]);
        });
    }

    public function getAvailableBalance(TechnicianProfile $profile): int
    {
        return (int) TechnicianLedgerEntry::query()
            ->where('technician_profile_id', $profile->id)
            ->sum('delta_amount');
    }

    /**
     * @return array<string, mixed>
     */
    public function getWalletSummary(TechnicianProfile $profile): array
    {
        $availableBalance = $this->getAvailableBalance($profile);

        $totals = TechnicianLedgerEntry::query()
            ->where('technician_profile_id', $profile->id)
            ->selectRaw("COALESCE(SUM(CASE WHEN entry_type = 'earning_credit' THEN delta_amount WHEN entry_type = 'refund_reversal' AND metadata->>'reverses_entry_type' = 'earning_credit' THEN delta_amount ELSE 0 END), 0) AS total_earned_net")
            ->selectRaw("COALESCE(SUM(CASE WHEN entry_type IN ('earning_credit', 'commission_debit') THEN commission_amount WHEN entry_type = 'refund_reversal' THEN -commission_amount ELSE 0 END), 0) AS total_commission_charged")
            ->selectRaw("COALESCE(SUM(CASE WHEN entry_type = 'commission_debit' THEN -delta_amount WHEN entry_type = 'refund_reversal' AND metadata->>'reverses_entry_type' = 'commission_debit' THEN -delta_amount ELSE 0 END), 0) AS total_cash_commission_due")
            ->selectRaw("COALESCE(SUM(CASE WHEN entry_type = 'refund_reversal' THEN delta_amount ELSE 0 END), 0) AS total_refund_reversals")
            ->first();

        $pendingPayoutAmount = (int) TechnicianPayoutRequest::query()
            ->where('technician_profile_id', $profile->id)
            ->whereIn('status', ['pending', 'approved'])
            ->sum('amount');

        $totalPaidOut = (int) TechnicianPayoutRequest::query()
            ->where('technician_profile_id', $profile->id)
            ->where('status', 'paid')
            ->sum('amount');

        $minPayout = max(1, (int) config('payments.payout.min_amount', 50000));
        $rateBps = max(0, min(10000, (int) config('payments.commission.rate_bps', 1500)));

        return [
            'currency' => (string) config('payments.payout.currency', 'IDR'),
            'available_balance' => $availableBalance,
            'pending_payout_amount' => $pendingPayoutAmount,
            'total_paid_out' => $totalPaidOut,
            'total_earned_net' => (int) ($totals?->total_earned_net ?? 0),
            'total_commission_charged' => (int) ($totals?->total_commission_charged ?? 0),
            'total_cash_commission_due' => (int) ($totals?->total_cash_commission_due ?? 0),
            'total_refund_reversals' => (int) ($totals?->total_refund_reversals ?? 0),
            'commission_rate_bps' => $rateBps,
            'commission_rate_percent' => $this->formatRatePercent($rateBps),
            'commission_base' => (string) config('payments.commission.base', 'invoice_total'),
            'min_payout_amount' => $minPayout,
            'can_request_payout' => $profile->verification_status === 'verified' && $availableBalance >= $minPayout,
        ];
    }

    /**
     * @param array{amount: int, bank_name: string, account_number: string, account_holder_name: string, notes?: string|null} $input
     */
    public function createPayoutRequest(
        TechnicianProfile $profile,
        int $requestedByUserId,
        array $input,
    ): TechnicianPayoutRequest {
        $amount = (int) $input['amount'];
        $minPayout = max(1, (int) config('payments.payout.min_amount', 50000));

        return DB::transaction(function () use ($profile, $requestedByUserId, $input, $amount, $minPayout): TechnicianPayoutRequest {
            /** @var TechnicianProfile $lockedProfile */
            $lockedProfile = TechnicianProfile::query()
                ->whereKey($profile->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($lockedProfile->verification_status !== 'verified') {
                throw ValidationException::withMessages([
                    'verification_status' => ['Akun mitra harus terverifikasi sebelum mengajukan penarikan dana.'],
                ]);
            }

            if ($amount < $minPayout) {
                throw ValidationException::withMessages([
                    'amount' => [sprintf('Minimal penarikan dana adalah Rp%s.', number_format($minPayout, 0, ',', '.'))],
                ]);
            }

            $availableBalance = $this->sumBalanceLocked($lockedProfile->id);
            if ($availableBalance < $amount) {
                throw ValidationException::withMessages([
                    'amount' => ['Saldo tersedia tidak mencukupi untuk penarikan ini.'],
                ]);
            }

            $payout = TechnicianPayoutRequest::query()->create([
                'public_id' => Str::uuid()->toString(),
                'payout_number' => $this->generatePayoutNumber(),
                'technician_profile_id' => $lockedProfile->id,
                'requested_by' => $requestedByUserId,
                'amount' => $amount,
                'currency' => (string) config('payments.payout.currency', 'IDR'),
                'bank_name' => trim($input['bank_name']),
                'account_number' => trim($input['account_number']),
                'account_holder_name' => trim($input['account_holder_name']),
                'status' => 'pending',
                'notes' => isset($input['notes']) && trim((string) $input['notes']) !== ''
                    ? trim((string) $input['notes'])
                    : null,
            ]);

            TechnicianLedgerEntry::query()->create([
                'public_id' => Str::uuid()->toString(),
                'technician_profile_id' => $lockedProfile->id,
                'payout_request_id' => $payout->id,
                'entry_type' => 'payout_reserve',
                'direction' => 'debit',
                'gross_amount' => $amount,
                'commission_rate_bps' => 0,
                'commission_amount' => 0,
                'delta_amount' => -$amount,
                'balance_after' => $availableBalance - $amount,
                'currency' => $payout->currency,
                'idempotency_key' => "payout:{$payout->id}:reserve",
                'description' => 'Cadangan dana penarikan '.$payout->payout_number,
                'metadata' => [
                    'payout_number' => $payout->payout_number,
                    'bank_name' => $payout->bank_name,
                ],
                'created_by_type' => 'technician',
                'created_by_id' => $requestedByUserId,
                'created_at' => now(),
            ]);

            return $payout->refresh();
        });
    }

    public function cancelPayoutRequest(
        TechnicianProfile $profile,
        TechnicianPayoutRequest $payout,
        int $actorUserId,
        ?string $reason = null,
    ): TechnicianPayoutRequest {
        return DB::transaction(function () use ($profile, $payout, $actorUserId, $reason): TechnicianPayoutRequest {
            /** @var TechnicianProfile $lockedProfile */
            $lockedProfile = TechnicianProfile::query()
                ->whereKey($profile->id)
                ->lockForUpdate()
                ->firstOrFail();

            /** @var TechnicianPayoutRequest $locked */
            $locked = TechnicianPayoutRequest::query()
                ->whereKey($payout->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ((int) $locked->technician_profile_id !== (int) $lockedProfile->id) {
                throw ValidationException::withMessages([
                    'payout' => ['Pengajuan penarikan tidak ditemukan.'],
                ]);
            }

            if ($locked->status !== 'pending') {
                throw ValidationException::withMessages([
                    'status' => ['Hanya pengajuan berstatus pending yang dapat dibatalkan oleh mitra.'],
                ]);
            }

            $locked->update([
                'status' => 'cancelled',
                'cancelled_at' => now(),
                'notes' => ($reason !== null && trim($reason) !== '')
                    ? trim($reason)
                    : $locked->notes,
            ]);

            $this->releasePayoutReserve(
                payout: $locked,
                profileId: $lockedProfile->id,
                actorType: 'technician',
                actorId: $actorUserId,
                description: 'Pengembalian dana pembatalan penarikan '.$locked->payout_number,
            );

            return $locked->refresh();
        });
    }

    public function approvePayoutRequest(
        TechnicianPayoutRequest $payout,
        int $adminId,
        ?string $adminNotes = null,
    ): TechnicianPayoutRequest {
        return DB::transaction(function () use ($payout, $adminId, $adminNotes): TechnicianPayoutRequest {
            /** @var TechnicianPayoutRequest $locked */
            $locked = TechnicianPayoutRequest::query()
                ->whereKey($payout->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->status !== 'pending') {
                throw ValidationException::withMessages([
                    'status' => ['Hanya pengajuan berstatus pending yang dapat disetujui.'],
                ]);
            }

            $locked->update([
                'status' => 'approved',
                'reviewed_by' => $adminId,
                'approved_at' => now(),
                'admin_notes' => ($adminNotes !== null && trim($adminNotes) !== '')
                    ? trim($adminNotes)
                    : $locked->admin_notes,
            ]);

            return $locked->refresh();
        });
    }

    public function markPayoutPaid(
        TechnicianPayoutRequest $payout,
        int $adminId,
        string $transferReference,
        ?string $adminNotes = null,
    ): TechnicianPayoutRequest {
        $reference = trim($transferReference);
        if ($reference === '') {
            throw ValidationException::withMessages([
                'transfer_reference' => ['Nomor referensi transfer wajib diisi.'],
            ]);
        }

        return DB::transaction(function () use ($payout, $adminId, $reference, $adminNotes): TechnicianPayoutRequest {
            /** @var TechnicianPayoutRequest $locked */
            $locked = TechnicianPayoutRequest::query()
                ->whereKey($payout->id)
                ->lockForUpdate()
                ->firstOrFail();

            if (! in_array($locked->status, ['pending', 'approved'], true)) {
                throw ValidationException::withMessages([
                    'status' => ['Hanya pengajuan pending atau approved yang dapat ditandai sudah dibayar.'],
                ]);
            }

            $now = now();
            $locked->update([
                'status' => 'paid',
                'reviewed_by' => $adminId,
                'approved_at' => $locked->approved_at ?? $now,
                'paid_at' => $now,
                'transfer_reference' => $reference,
                'admin_notes' => ($adminNotes !== null && trim($adminNotes) !== '')
                    ? trim($adminNotes)
                    : $locked->admin_notes,
            ]);

            return $locked->refresh();
        });
    }

    public function rejectPayoutRequest(
        TechnicianPayoutRequest $payout,
        int $adminId,
        string $adminNotes,
    ): TechnicianPayoutRequest {
        $notes = trim($adminNotes);
        if ($notes === '') {
            throw ValidationException::withMessages([
                'admin_notes' => ['Alasan penolakan wajib diisi.'],
            ]);
        }

        return DB::transaction(function () use ($payout, $adminId, $notes): TechnicianPayoutRequest {
            /** @var TechnicianProfile $lockedProfile */
            $lockedProfile = TechnicianProfile::query()
                ->whereKey($payout->technician_profile_id)
                ->lockForUpdate()
                ->firstOrFail();

            /** @var TechnicianPayoutRequest $locked */
            $locked = TechnicianPayoutRequest::query()
                ->whereKey($payout->id)
                ->lockForUpdate()
                ->firstOrFail();

            if (! in_array($locked->status, ['pending', 'approved'], true)) {
                throw ValidationException::withMessages([
                    'status' => ['Hanya pengajuan pending atau approved yang dapat ditolak.'],
                ]);
            }

            $locked->update([
                'status' => 'rejected',
                'reviewed_by' => $adminId,
                'rejected_at' => now(),
                'admin_notes' => $notes,
            ]);

            $this->releasePayoutReserve(
                payout: $locked,
                profileId: $lockedProfile->id,
                actorType: 'admin',
                actorId: $adminId,
                description: 'Pengembalian dana penolakan penarikan '.$locked->payout_number,
            );

            return $locked->refresh();
        });
    }

    /**
     * @return array<string, mixed>
     */
    public function transformLedgerEntry(TechnicianLedgerEntry $entry): array
    {
        return [
            'public_id' => $entry->public_id,
            'entry_type' => $entry->entry_type,
            'direction' => $entry->direction,
            'gross_amount' => (int) $entry->gross_amount,
            'commission_rate_bps' => (int) $entry->commission_rate_bps,
            'commission_amount' => (int) $entry->commission_amount,
            'delta_amount' => (int) $entry->delta_amount,
            'balance_after' => (int) $entry->balance_after,
            'currency' => $entry->currency,
            'description' => $entry->description,
            'metadata' => $entry->metadata ?? [],
            'created_at' => $entry->created_at?->toIso8601String(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function transformPayoutRequest(TechnicianPayoutRequest $payout): array
    {
        return [
            'public_id' => $payout->public_id,
            'payout_number' => $payout->payout_number,
            'amount' => (int) $payout->amount,
            'currency' => $payout->currency,
            'bank_name' => $payout->bank_name,
            'account_number' => $payout->account_number,
            'account_holder_name' => $payout->account_holder_name,
            'status' => $payout->status,
            'notes' => $payout->notes,
            'admin_notes' => $payout->admin_notes,
            'transfer_reference' => $payout->transfer_reference,
            'approved_at' => $payout->approved_at?->toIso8601String(),
            'paid_at' => $payout->paid_at?->toIso8601String(),
            'rejected_at' => $payout->rejected_at?->toIso8601String(),
            'cancelled_at' => $payout->cancelled_at?->toIso8601String(),
            'created_at' => $payout->created_at?->toIso8601String(),
        ];
    }

    private function releasePayoutReserve(
        TechnicianPayoutRequest $payout,
        int $profileId,
        string $actorType,
        int $actorId,
        string $description,
    ): ?TechnicianLedgerEntry {
        $reserveExists = TechnicianLedgerEntry::query()
            ->where('idempotency_key', "payout:{$payout->id}:reserve")
            ->exists();

        if (! $reserveExists) {
            return null;
        }

        $releaseKey = "payout:{$payout->id}:release";
        $existingRelease = TechnicianLedgerEntry::query()
            ->where('idempotency_key', $releaseKey)
            ->first();

        if ($existingRelease !== null) {
            return $existingRelease;
        }

        $balanceBefore = $this->sumBalanceLocked($profileId);

        return TechnicianLedgerEntry::query()->create([
            'public_id' => Str::uuid()->toString(),
            'technician_profile_id' => $profileId,
            'payout_request_id' => $payout->id,
            'entry_type' => 'payout_refund',
            'direction' => 'credit',
            'gross_amount' => (int) $payout->amount,
            'commission_rate_bps' => 0,
            'commission_amount' => 0,
            'delta_amount' => (int) $payout->amount,
            'balance_after' => $balanceBefore + (int) $payout->amount,
            'currency' => $payout->currency,
            'idempotency_key' => $releaseKey,
            'description' => $description,
            'metadata' => [
                'payout_number' => $payout->payout_number,
                'released_status' => $payout->status,
            ],
            'created_by_type' => $actorType,
            'created_by_id' => $actorId,
            'created_at' => now(),
        ]);
    }

    private function sumBalanceLocked(int $profileId): int
    {
        return (int) TechnicianLedgerEntry::query()
            ->where('technician_profile_id', $profileId)
            ->sum('delta_amount');
    }

    private function generatePayoutNumber(): string
    {
        return 'PO-'.now()->format('Ymd').'-'.strtoupper(Str::random(6));
    }

    private function formatRatePercent(int $rateBps): string
    {
        $percent = $rateBps / 100;

        return fmod($percent, 1.0) === 0.0
            ? (string) (int) $percent
            : rtrim(rtrim(number_format($percent, 2, '.', ''), '0'), '.');
    }
}