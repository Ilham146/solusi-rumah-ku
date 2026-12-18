<?php

namespace App\Jobs;

use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class SendWhatsAppMessageJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 2;

    public int $backoff = 15;

    public function __construct(
        public readonly string $phone,
        public readonly string $message,
        public readonly string $context = 'booking_notification',
    ) {
        $this->onQueue('default');
    }

    public function handle(): void
    {
        if (! (bool) config('services.wa_gateway.notifications_enabled', false)) {
            return;
        }

        $baseUrl = rtrim((string) config('services.wa_gateway.base_url'), '/');
        $token = (string) config('services.wa_gateway.internal_token');
        $timeout = (int) config('services.wa_gateway.timeout_seconds', 10);

        if ($baseUrl === '' || $token === '') {
            Log::warning('Notifikasi WA dilewati: WA_GATEWAY_BASE_URL/TOKEN belum diset.', [
                'context' => $this->context,
            ]);

            return;
        }

        $maskedPhone = $this->maskPhone($this->phone);

        try {
            $response = Http::timeout($timeout)
                ->acceptJson()
                ->withToken($token)
                ->post("{$baseUrl}/send-message", [
                    'phone' => $this->phone,
                    'message' => mb_substr(trim($this->message), 0, 1000),
                ]);

            if (! $response->successful()) {
                Log::warning('Gagal mengirim notifikasi WA via wa-gateway.', [
                    'context' => $this->context,
                    'phone' => $maskedPhone,
                    'status' => $response->status(),
                ]);
            }
        } catch (ConnectionException $e) {
            Log::warning('Koneksi wa-gateway bermasalah saat kirim notifikasi.', [
                'context' => $this->context,
                'phone' => $maskedPhone,
                'error' => $e->getMessage(),
            ]);
        }
    }

    private function maskPhone(string $phone): string
    {
        $len = strlen($phone);
        if ($len <= 7) {
            return '****';
        }

        return substr($phone, 0, 4).'****'.substr($phone, -3);
    }
}