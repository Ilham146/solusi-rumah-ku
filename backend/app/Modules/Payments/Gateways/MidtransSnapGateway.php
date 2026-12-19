<?php

namespace App\Modules\Payments\Gateways;

use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Modules\Payments\Contracts\PaymentGatewayInterface;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class MidtransSnapGateway implements PaymentGatewayInterface
{
    public function provider(): string
    {
        return 'midtrans';
    }

    public function createTransaction(
        BookingInvoice $invoice,
        BookingPayment $payment,
        Booking $booking,
    ): array {
        $serverKey = trim((string) config('payments.midtrans.server_key', ''));
        if ($serverKey === '') {
            throw new RuntimeException('MIDTRANS_SERVER_KEY belum dikonfigurasi.');
        }

        $snapUrl = (string) config('payments.midtrans.snap_url');
        $timeout = max(3, (int) config('payments.midtrans.timeout_seconds', 15));
        $expiryMinutes = max(5, (int) config('payments.default_expiry_minutes', 60));

        $payload = [
            'transaction_details' => [
                'order_id' => $payment->external_order_id,
                'gross_amount' => (int) $payment->amount,
            ],
            'customer_details' => [
                'first_name' => (string) ($booking->customer?->name ?? 'Pelanggan'),
                'email' => (string) ($booking->customer?->email ?? ''),
                'phone' => (string) ($booking->customer?->phone ?? ''),
            ],
            'item_details' => [
                [
                    'id' => (string) $invoice->invoice_number,
                    'price' => (int) $payment->amount,
                    'quantity' => 1,
                    'name' => mb_substr('Layanan '.($booking->service?->name ?? $booking->booking_code), 0, 50),
                ],
            ],
            'expiry' => [
                'unit' => 'minute',
                'duration' => $expiryMinutes,
            ],
        ];

        if ($payment->payment_channel !== null && $payment->payment_channel !== '') {
            $payload['enabled_payments'] = [$payment->payment_channel];
        }

        $response = Http::withBasicAuth($serverKey, '')
            ->acceptJson()
            ->timeout($timeout)
            ->post($snapUrl, $payload);

        if (! $response->successful()) {
            throw new RuntimeException('Gagal membuat transaksi pembayaran pada Midtrans.');
        }

        $body = $response->json();
        $token = is_array($body) ? ($body['token'] ?? null) : null;
        $redirectUrl = is_array($body) ? ($body['redirect_url'] ?? null) : null;

        if (! is_string($token) || $token === '') {
            throw new RuntimeException('Respons Midtrans tidak menyertakan token transaksi.');
        }

        return [
            'snap_token' => $token,
            'payment_url' => is_string($redirectUrl) ? $redirectUrl : null,
            'expires_at' => now()->addMinutes($expiryMinutes),
            'metadata' => [
                'mode' => config('payments.midtrans.is_production') ? 'production' : 'sandbox',
            ],
        ];
    }

    public function verifyWebhookSignature(array $payload): bool
    {
        $secrets = $this->resolveWebhookSignatureSecrets();
        if ($secrets === []) {
            return false;
        }

        $orderId = (string) ($payload['order_id'] ?? '');
        $statusCode = (string) ($payload['status_code'] ?? '');
        $grossAmount = (string) ($payload['gross_amount'] ?? '');
        $signatureKey = strtolower((string) ($payload['signature_key'] ?? ''));

        if ($orderId === '' || $statusCode === '' || $grossAmount === '' || $signatureKey === '') {
            return false;
        }

        $raw = $orderId.$statusCode.$grossAmount;
        $matched = false;

        foreach ($secrets as $secret) {
            $expected = hash('sha512', $raw.$secret);
            if (hash_equals($expected, $signatureKey)) {
                $matched = true;
            }
        }

        return $matched;
    }

    /**
     * @return list<string>
     */
    private function resolveWebhookSignatureSecrets(): array
    {
        $current = trim((string) config('payments.midtrans.signature_secret_key', ''));
        $previous = trim((string) config('payments.midtrans.signature_secret_key_previous', ''));

        $dedicated = array_values(array_unique(array_filter(
            [$current, $previous],
            static fn (string $value): bool => $value !== '',
        )));

        if ($dedicated !== []) {
            return $dedicated;
        }

        $serverKey = trim((string) config('payments.midtrans.server_key', ''));

        return $serverKey !== '' ? [$serverKey] : [];
    }

    public function mapWebhookStatus(array $payload): string
    {
        $txStatus = strtolower((string) ($payload['transaction_status'] ?? ''));
        $fraudStatus = strtolower((string) ($payload['fraud_status'] ?? ''));

        return match ($txStatus) {
            'settlement' => 'paid',
            'capture' => match ($fraudStatus) {
                'challenge' => 'pending',
                'deny' => 'failed',
                default => 'paid',
            },
            'pending' => 'pending',
            'expire' => 'expired',
            'cancel' => 'cancelled',
            'deny' => 'failed',
            'refund', 'partial_refund', 'chargeback', 'partial_chargeback' => 'refunded',
            default => 'pending',
        };
    }
}