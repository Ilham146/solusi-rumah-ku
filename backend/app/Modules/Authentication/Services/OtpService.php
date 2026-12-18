<?php

namespace App\Modules\Authentication\Services;

use App\Models\OtpVerification;
use App\Models\User;
use App\Modules\Authentication\Contracts\OtpChannelInterface;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use RuntimeException;

class OtpService
{
    public function __construct(
        private readonly OtpChannelInterface $primaryChannel,
        private readonly ?OtpChannelInterface $fallbackChannel = null,
    ) {}

    public static function normalizePhone(string $raw): string
    {
        $digits = preg_replace('/\D+/', '', $raw) ?? '';
        if (str_starts_with($digits, '0')) {
            return '62'.substr($digits, 1);
        }
        if (str_starts_with($digits, '8')) {
            return '62'.$digits;
        }
        return $digits;
    }

    /**
     * @return array{channel: string, ttl_minutes: int}
     */
    public function issueAndSend(string $purpose, User $user): array
    {
        $ttlMinutes = (int) config('services.otp.ttl_minutes', 5);
        $maxAttempts = (int) config('services.otp.max_attempts', 5);
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        $primaryDest = $this->destinationFor($this->primaryChannel, $user);

        $record = DB::transaction(function () use ($user, $purpose, $primaryDest, $code, $ttlMinutes, $maxAttempts) {
            OtpVerification::where('user_id', $user->id)
                ->where('purpose', $purpose)
                ->whereNull('verified_at')
                ->delete();

            return OtpVerification::create([
                'user_id' => $user->id,
                'purpose' => $purpose,
                'channel' => $this->primaryChannel->channelName(),
                'destination' => $primaryDest,
                'code_hash' => Hash::make($code),
                'attempts' => 0,
                'max_attempts' => $maxAttempts,
                'expires_at' => now()->addMinutes($ttlMinutes),
            ]);
        });

        if ($this->trySend($this->primaryChannel, $primaryDest, $code, $ttlMinutes)) {
            return [
                'channel' => $this->primaryChannel->channelName(),
                'ttl_minutes' => $ttlMinutes,
            ];
        }

        if (
            $this->fallbackChannel !== null
            && $this->fallbackChannel->channelName() !== $this->primaryChannel->channelName()
        ) {
            $fallbackDest = $this->destinationFor($this->fallbackChannel, $user);
            $record->forceFill([
                'channel' => $this->fallbackChannel->channelName(),
                'destination' => $fallbackDest,
            ])->save();

            if ($this->trySend($this->fallbackChannel, $fallbackDest, $code, $ttlMinutes)) {
                return [
                    'channel' => $this->fallbackChannel->channelName(),
                    'ttl_minutes' => $ttlMinutes,
                ];
            }
        }

        $record->delete();
        throw new RuntimeException('Gagal mengirim kode OTP melalui kanal utama maupun cadangan.');
    }

    public function verify(string $phone, string $purpose, string $code): ?OtpVerification
    {
        $normalized = self::normalizePhone($phone);
        $user = User::where('phone', $normalized)->first();

        if (! $user) {
            return null;
        }

        return DB::transaction(function () use ($user, $purpose, $code) {
            $record = OtpVerification::where('user_id', $user->id)
                ->where('purpose', $purpose)
                ->whereNull('verified_at')
                ->where('expires_at', '>', now())
                ->latest('id')
                ->lockForUpdate()
                ->first();

            if (! $record || $record->attempts >= $record->max_attempts) {
                return null;
            }

            if (! Hash::check($code, $record->code_hash)) {
                $record->increment('attempts');
                return null;
            }

            $record->forceFill(['verified_at' => now()])->save();
            return $record;
        });
    }

    private function destinationFor(OtpChannelInterface $channel, User $user): string
    {
        return $channel->channelName() === 'email'
            ? strtolower($user->email)
            : self::normalizePhone($user->phone);
    }

    private function trySend(
        OtpChannelInterface $channel,
        string $destination,
        string $code,
        int $ttlMinutes,
    ): bool {
        try {
            return $channel->sendOtp($destination, $code, $ttlMinutes);
        } catch (\Throwable $e) {
            Log::warning('Pengiriman OTP gagal', [
                'channel' => $channel->channelName(),
                'error' => $e->getMessage(),
            ]);
            return false;
        }
    }
}