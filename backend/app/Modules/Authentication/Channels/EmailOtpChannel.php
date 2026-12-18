<?php

namespace App\Modules\Authentication\Channels;

use App\Modules\Authentication\Contracts\OtpChannelInterface;
use Illuminate\Support\Facades\Mail;

class EmailOtpChannel implements OtpChannelInterface
{
    public function channelName(): string
    {
        return 'email';
    }

    public function sendOtp(string $destination, string $code, int $ttlMinutes): bool
    {
        $body = "Kode OTP Solusi Rumah Ku kamu: {$code}.\n"
            . "Berlaku selama {$ttlMinutes} menit.\n"
            . 'Jangan bagikan kode ini kepada siapa pun.';

        Mail::raw($body, function ($message) use ($destination) {
            $message->to($destination)
                ->subject('Kode OTP Solusi Rumah Ku');
        });

        return true;
    }
}