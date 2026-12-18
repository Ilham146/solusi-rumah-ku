<?php

namespace App\Modules\Authentication\Channels;

use App\Modules\Authentication\Contracts\OtpChannelInterface;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class WhatsAppOtpChannel implements OtpChannelInterface
{
    public function channelName(): string
    {
        return 'whatsapp_webjs';
    }

    public function sendOtp(string $destination, string $code, int $ttlMinutes): bool
    {
        $baseUrl = rtrim((string) config('services.wa_gateway.base_url'), '/');
        $token = (string) config('services.wa_gateway.internal_token');
        $timeout = (int) config('services.wa_gateway.timeout_seconds', 10);

        if ($baseUrl === '' || $token === '') {
            Log::error('WA_GATEWAY_BASE_URL atau WA_GATEWAY_INTERNAL_TOKEN belum dikonfigurasi.');
            return false;
        }

        $response = Http::timeout($timeout)
            ->acceptJson()
            ->withToken($token)
            ->post("{$baseUrl}/send-otp", [
                'phone' => $destination,
                'message' => "Kode OTP Solusi Rumah Ku kamu: {$code}. Berlaku {$ttlMinutes} menit. Jangan bagikan kode ini kepada siapa pun.",
            ]);

        if (! $response->successful()) {
            Log::warning('Gagal kirim OTP via wa-gateway', [
                'status' => $response->status(),
            ]);
            return false;
        }

        return (bool) $response->json('sent', true);
    }
}