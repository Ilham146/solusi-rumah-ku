<?php

namespace App\Modules\Payments\Contracts;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use Carbon\CarbonInterface;

interface PaymentGatewayInterface
{
    public function provider(): string;

    /**
     * @return array{snap_token: ?string, payment_url: ?string, expires_at: ?CarbonInterface, metadata: array<string, mixed>}
     */
    public function createTransaction(
        BookingInvoice $invoice,
        BookingPayment $payment,
        Booking $booking,
    ): array;

    /**
     * @param  array<string, mixed>  $payload
     */
    public function verifyWebhookSignature(array $payload): bool;

    /**
     * @param  array<string, mixed>  $payload
     */
    public function mapWebhookStatus(array $payload): string;
}