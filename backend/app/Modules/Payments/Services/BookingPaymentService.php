<?php

namespace App\Modules\Payments\Services;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Events\BookingPaymentUpdated;
use App\Models\BookingPayment;
use App\Models\User;
use App\Modules\Payments\Contracts\PaymentGatewayInterface;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use RuntimeException;
use Throwable;

class BookingPaymentService
{
    public function __construct(
        private readonly BookingInvoiceService $invoiceService,
        private readonly PaymentGatewayResolver $gatewayResolver,
        private readonly TechnicianLedgerService $ledgerService,
    ) {}

    public function initiatePayment(
        Booking $booking,
        User $actor,
        string $method,
        ?string $paymentChannel = null,
    ): BookingPayment {
        $invoice = $this->invoiceService->ensureInvoiceForCompletedBooking($booking);

        $payment = DB::transaction(function () use ($invoice, $booking, $actor, $method, $paymentChannel): BookingPayment {
            /** @var BookingInvoice $lockedInvoice */
            $lockedInvoice = BookingInvoice::query()->whereKey($invoice->getKey())->lockForUpdate()->firstOrFail();

            if ($lockedInvoice->status === 'paid') {
                throw ValidationException::withMessages([
                    'invoice' => ['Tagihan ini sudah lunas.'],
                ]);
            }

            if ($lockedInvoice->status === 'void') {
                throw ValidationException::withMessages([
                    'invoice' => ['Tagihan ini sudah dibatalkan.'],
                ]);
            }

            if ((int) $lockedInvoice->total_amount <= 0) {
                throw ValidationException::withMessages([
                    'invoice' => ['Tidak ada sisa tagihan yang perlu dibayar.'],
                ]);
            }

            BookingPayment::query()
                ->where('booking_invoice_id', $lockedInvoice->id)
                ->where('status', 'pending')
                ->update(['status' => 'cancelled', 'updated_at' => now()]);

            $provider = $method === 'cash'
                ? 'cash'
                : $this->gatewayResolver->resolve()->provider();

            return BookingPayment::create([
                'booking_invoice_id' => $lockedInvoice->id,
                'booking_id' => $booking->id,
                'initiated_by' => $actor->id,
                'method' => $method,
                'provider' => $provider,
                'external_order_id' => 'SRK-PAY-'.Str::upper(Str::random(12)),
                'payment_channel' => $method === 'cash' ? 'cash' : $paymentChannel,
                'amount' => (int) $lockedInvoice->total_amount,
                'currency' => $lockedInvoice->currency,
                'status' => 'pending',
                'metadata' => [],
            ]);
        });

        if ($method === 'cash') {
            return $payment;
        }

        // Panggilan HTTP ke gateway berada di luar DB transaction agar row lock tidak tertahan.
        $gateway = $this->gatewayResolver->resolve();
        $booking->loadMissing(['customer:id,name,email,phone', 'service:id,name']);

        try {
            $tx = $gateway->createTransaction($invoice, $payment, $booking);

            $payment->forceFill([
                'snap_token' => $tx['snap_token'],
                'payment_url' => $tx['payment_url'],
                'expires_at' => $tx['expires_at'],
                'metadata' => array_merge($payment->metadata ?? [], $tx['metadata']),
            ])->save();

            return $payment->refresh();
        } catch (Throwable $e) {
            $payment->forceFill([
                'status' => 'failed',
                'metadata' => array_merge($payment->metadata ?? [], [
                    'error' => 'gateway_init_failed',
                ]),
            ])->save();

            throw new RuntimeException($e->getMessage() ?: 'Gagal membuat transaksi pembayaran.', previous: $e);
        }
    }

    public function confirmCashPayment(
        BookingPayment $payment,
        string $actorType,
        ?int $actorId = null,
    ): BookingPayment {
        $updated = DB::transaction(function () use ($payment, $actorType, $actorId): BookingPayment {
            /** @var BookingPayment $locked */
            $locked = BookingPayment::query()->whereKey($payment->getKey())->lockForUpdate()->firstOrFail();
            /** @var BookingInvoice $invoice */
            $invoice = BookingInvoice::query()->whereKey($locked->booking_invoice_id)->lockForUpdate()->firstOrFail();

            if ($locked->method !== 'cash') {
                throw ValidationException::withMessages([
                    'payment' => ['Konfirmasi tunai hanya berlaku untuk pembayaran metode cash.'],
                ]);
            }

            if ($locked->status === 'paid') {
                return $locked;
            }

            if ($locked->status !== 'pending') {
                throw ValidationException::withMessages([
                    'payment' => ["Pembayaran dengan status {$locked->status} tidak dapat dikonfirmasi."],
                ]);
            }

            if ($invoice->status === 'void') {
                throw ValidationException::withMessages([
                    'invoice' => ['Tagihan sudah dibatalkan.'],
                ]);
            }

            $now = now();
            $locked->forceFill([
                'status' => 'paid',
                'paid_at' => $now,
                'confirmed_by_type' => $actorType,
                'confirmed_by_id' => $actorId,
            ])->save();

            if ($invoice->status !== 'paid') {
                $invoice->forceFill([
                    'status' => 'paid',
                    'paid_at' => $now,
                ])->save();
            }

            BookingPayment::query()
                ->where('booking_invoice_id', $invoice->id)
                ->where('id', '!=', $locked->id)
                ->where('status', 'pending')
                ->update(['status' => 'cancelled', 'updated_at' => $now]);

            $this->ledgerService->recordPaymentSettled(
                payment: $locked,
                actorType: $actorType,
                actorId: $actorId,
            );

            return $locked->refresh();
        });

        $this->broadcastPaymentUpdated($updated);

        return $updated;
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array{ok: bool, http_status: int, message: string, payment?: BookingPayment}
     */
    public function handleWebhook(PaymentGatewayInterface $gateway, array $payload): array
    {
        if (! $gateway->verifyWebhookSignature($payload)) {
            return [
                'ok' => false,
                'http_status' => 403,
                'message' => 'Signature webhook tidak valid.',
            ];
        }

        $orderId = (string) ($payload['order_id'] ?? '');
        if ($orderId === '') {
            return [
                'ok' => false,
                'http_status' => 422,
                'message' => 'order_id wajib diisi.',
            ];
        }

        $payment = BookingPayment::query()
            ->where('external_order_id', $orderId)
            ->where('provider', $gateway->provider())
            ->first();

        if ($payment === null) {
            return [
                'ok' => false,
                'http_status' => 404,
                'message' => 'Transaksi pembayaran tidak ditemukan.',
            ];
        }

        $rawGross = $payload['gross_amount'] ?? null;
        if (! is_numeric($rawGross) || abs((float) $rawGross - (int) $payment->amount) > 0.001) {
            return [
                'ok' => false,
                'http_status' => 422,
                'message' => 'Nominal pembayaran tidak sesuai dengan tagihan.',
            ];
        }

        $mappedStatus = $gateway->mapWebhookStatus($payload);
        $safeWebhookMeta = array_filter([
            'transaction_status' => $payload['transaction_status'] ?? null,
            'fraud_status' => $payload['fraud_status'] ?? null,
            'status_code' => $payload['status_code'] ?? null,
            'payment_type' => $payload['payment_type'] ?? null,
            'transaction_id' => $payload['transaction_id'] ?? null,
        ], static fn ($v): bool => $v !== null && $v !== '');

        $updated = DB::transaction(function () use ($payment, $mappedStatus, $payload, $safeWebhookMeta): BookingPayment {
            /** @var BookingPayment $locked */
            $locked = BookingPayment::query()->whereKey($payment->getKey())->lockForUpdate()->firstOrFail();
            /** @var BookingInvoice $invoice */
            $invoice = BookingInvoice::query()->whereKey($locked->booking_invoice_id)->lockForUpdate()->firstOrFail();

            $metadata = array_merge($locked->metadata ?? [], ['last_webhook' => $safeWebhookMeta]);
            $txId = isset($payload['transaction_id']) ? (string) $payload['transaction_id'] : $locked->provider_transaction_id;
            $channel = isset($payload['payment_type']) ? (string) $payload['payment_type'] : $locked->payment_channel;

            // Cegah downgrade status paid ke pending/failed/expired/cancelled
            if ($locked->status === 'paid' && $mappedStatus !== 'refunded') {
                $locked->forceFill([
                    'provider_transaction_id' => $txId,
                    'metadata' => $metadata,
                ])->save();

                return $locked->refresh();
            }

            // Cegah status terminal non-paid mundur menjadi pending
            if (in_array($locked->status, ['failed', 'expired', 'cancelled', 'refunded'], true) && $mappedStatus === 'pending') {
                $locked->forceFill(['metadata' => $metadata])->save();

                return $locked->refresh();
            }

            $updates = [
                'status' => $mappedStatus,
                'provider_transaction_id' => $txId,
                'payment_channel' => $channel,
                'metadata' => $metadata,
            ];

            $shouldRecordSettled = false;
            $shouldRecordRefunded = false;

            if ($mappedStatus === 'paid') {
                $now = now();
                $updates['paid_at'] = $locked->paid_at ?? $now;
                $updates['confirmed_by_type'] = $locked->confirmed_by_type ?? 'webhook';

                if ($invoice->status === 'paid') {
                    $paidElsewhere = BookingPayment::query()
                        ->where('booking_invoice_id', $invoice->id)
                        ->where('id', '!=', $locked->id)
                        ->where('status', 'paid')
                        ->exists();
                    if ($paidElsewhere) {
                        $updates['metadata'] = array_merge($metadata, ['duplicate_paid' => true]);
                    } else {
                        $shouldRecordSettled = true;
                    }
                } elseif ($invoice->status !== 'void') {
                    $invoice->forceFill([
                        'status' => 'paid',
                        'paid_at' => $now,
                    ])->save();
                    $shouldRecordSettled = true;
                }
            } elseif ($mappedStatus === 'refunded') {
                $shouldRecordRefunded = true;
            }

            $locked->forceFill($updates)->save();

            if ($shouldRecordSettled) {
                $this->ledgerService->recordPaymentSettled(
                    payment: $locked,
                    actorType: 'webhook',
                    actorId: null,
                );
            } elseif ($shouldRecordRefunded) {
                $this->ledgerService->recordPaymentRefunded(
                    payment: $locked,
                    actorType: 'webhook',
                    actorId: null,
                );
            }

            return $locked->refresh();
        });

        $this->broadcastPaymentUpdated($updated);

        return [
            'ok' => true,
            'http_status' => 200,
            'message' => 'Webhook berhasil diproses.',
            'payment' => $updated,
        ];
    }

    private function broadcastPaymentUpdated(BookingPayment $payment): void
    {
        $payment->loadMissing(['booking:id,public_id', 'invoice:id,public_id,status']);
        $booking = $payment->booking;
        $invoice = $payment->invoice;

        if ($booking === null || $invoice === null) {
            return;
        }

        event(new BookingPaymentUpdated(
            bookingPublicId: (string) $booking->public_id,
            invoicePublicId: (string) $invoice->public_id,
            invoiceStatus: (string) $invoice->status,
            paymentPublicId: (string) $payment->public_id,
            paymentStatus: (string) $payment->status,
            method: (string) $payment->method,
            provider: (string) $payment->provider,
            amount: (int) $payment->amount,
            confirmedByType: $payment->confirmed_by_type,
            paidAtIso: $payment->paid_at?->toIso8601String(),
        ));
    }
}