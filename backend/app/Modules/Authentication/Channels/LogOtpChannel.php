<?php

namespace App\Modules\Authentication\Channels;

use App\Modules\Authentication\Contracts\OtpChannelInterface;
use Illuminate\Support\Facades\Log;

class LogOtpChannel implements OtpChannelInterface
{
    public function channelName(): string
    {
        return 'log';
    }

    public function sendOtp(string $destination, string $code, int $ttlMinutes): bool
    {
        if (app()->environment(['local', 'testing'])) {
            Log::info('DEV OTP', [
                'destination' => $destination,
                'code' => $code,
                'ttl_minutes' => $ttlMinutes,
            ]);
        }

        return true;
    }
}