<?php

namespace App\Modules\Authentication\Contracts;

interface OtpChannelInterface
{
    public function channelName(): string;

    public function sendOtp(string $destination, string $code, int $ttlMinutes): bool;
}