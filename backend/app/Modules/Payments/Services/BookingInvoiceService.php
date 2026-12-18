<?php

namespace App\Modules\Payments\Services;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Modules\Bookings\Enums\BookingStatus;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class BookingInvoiceService
{
    public function ensureInvoiceForCompletedBooking(Booking $booking): BookingInvoice
    {
        return DB::transaction(function () use ($booking): BookingInvoice {
            /** @var Booking $locked */
            $locked = Booking::query()->whereKey($booking->getKey())->lockForUpdate()->firstOrFail();

            if ($locked->status !== BookingStatus::Completed) {
                throw ValidationException::withMessages([
                    'booking' => ['Invoice hanya tersedia setelah pesanan selesai.'],
                ]);
            }

            $existing = BookingInvoice::query()
                ->where('booking_id', $locked->id)
                ->lockForUpdate()
                ->first();

            if ($existing !== null) {
                return $existing;
            }

            $baseFee = max(0, (int) $locked->base_service_fee);
            $visitFee = max(0, (int) $locked->visit_fee);
            $estimatedTotal = (int) ($locked->total_estimated_fee ?: ($baseFee + $visitFee));
            $targetTotal = $locked->final_fee !== null
                ? max(0, (int) $locked->final_fee)
                : max(0, $estimatedTotal);
            $adjustmentFee = $targetTotal - ($baseFee + $visitFee);
            $isZeroTotal = $targetTotal === 0;

            return BookingInvoice::create([
                'invoice_number' => $this->generateUniqueInvoiceNumber(),
                'booking_id' => $locked->id,
                'base_service_fee' => $baseFee,
                'visit_fee' => $visitFee,
                'adjustment_fee' => $adjustmentFee,
                'total_amount' => $targetTotal,
                'currency' => $locked->currency ?: 'IDR',
                'status' => $isZeroTotal ? 'paid' : 'issued',
                'issued_at' => now(),
                'paid_at' => $isZeroTotal ? now() : null,
            ]);
        });
    }

    /**
     * @return array<string, mixed>
     */
    public function transformInvoice(BookingInvoice $invoice, bool $includePayments = true): array
    {
        $payload = [
            'public_id' => $invoice->public_id,
            'invoice_number' => $invoice->invoice_number,
            'base_service_fee' => (int) $invoice->base_service_fee,
            'visit_fee' => (int) $invoice->visit_fee,
            'adjustment_fee' => (int) $invoice->adjustment_fee,
            'total_amount' => (int) $invoice->total_amount,
            'currency' => $invoice->currency,
            'status' => $invoice->status,
            'issued_at' => $invoice->issued_at?->toIso8601String(),
            'paid_at' => $invoice->paid_at?->toIso8601String(),
            'voided_at' => $invoice->voided_at?->toIso8601String(),
            'notes' => $invoice->notes,
        ];

        if ($includePayments) {
            $payments = $invoice->relationLoaded('payments')
                ? $invoice->payments
                : $invoice->payments()->orderByDesc('id')->get();

            $payload['payments'] = $payments
                ->map(fn (BookingPayment $p): array => $this->transformPayment($p))
                ->values()
                ->all();
        }

        return $payload;
    }

    /**
     * @return array<string, mixed>
     */
    public function transformPayment(BookingPayment $payment): array
    {
        return [
            'public_id' => $payment->public_id,
            'method' => $payment->method,
            'provider' => $payment->provider,
            'external_order_id' => $payment->external_order_id,
            'payment_channel' => $payment->payment_channel,
            'amount' => (int) $payment->amount,
            'currency' => $payment->currency,
            'status' => $payment->status,
            'snap_token' => $payment->snap_token,
            'payment_url' => $payment->payment_url,
            'expires_at' => $payment->expires_at?->toIso8601String(),
            'paid_at' => $payment->paid_at?->toIso8601String(),
            'confirmed_by_type' => $payment->confirmed_by_type,
            'created_at' => $payment->created_at?->toIso8601String(),
        ];
    }

    private function generateUniqueInvoiceNumber(): string
    {
        $datePrefix = now('Asia/Makassar')->format('Ymd');
        for ($i = 0; $i < 10; $i++) {
            $candidate = 'INV-'.$datePrefix.'-'.Str::upper(Str::random(6));
            if (! BookingInvoice::query()->where('invoice_number', $candidate)->exists()) {
                return $candidate;
            }
        }

        return 'INV-'.$datePrefix.'-'.Str::upper(Str::random(10));
    }
}