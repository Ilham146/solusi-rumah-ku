<?php

namespace App\Modules\Payments\Gateways;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Modules\Payments\Contracts\PaymentGatewayInterface;

class MockPaymentGateway implements PaymentGatewayInterface
{
    public function provider(): string
    {
        return 'mock';
    }

    public function createTransaction(
        BookingInvoice $invoice,
        BookingPayment $payment,
        Booking $booking,
    ): array {
        $expiryMinutes = max(5, (int) config('payments.default_expiry_minutes', 60));

        return [
            'snap_token' => 'mock-'.$payment->external_order_id,
            'payment_url' => null,
            'expires_at' => now()->addMinutes($expiryMinutes),
            'metadata' => [
                'mode' => 'mock',
                'channel' => $payment->payment_channel ?: 'qris',
            ],
        ];
    }

    public function verifyWebhookSignature(array $payload): bool
    {
        return false;
    }

    public function mapWebhookStatus(array $payload): string
    {
        return 'pending';
    }
}