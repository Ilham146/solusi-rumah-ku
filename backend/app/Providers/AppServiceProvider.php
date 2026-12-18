<?php

namespace App\Providers;

use App\Models\Home;
use App\Modules\Authentication\Channels\EmailOtpChannel;
use App\Modules\Authentication\Channels\LogOtpChannel;
use App\Modules\Authentication\Channels\WhatsAppOtpChannel;
use App\Modules\Authentication\Contracts\OtpChannelInterface;
use App\Modules\Authentication\Services\OtpService;
use App\Policies\HomePolicy;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use InvalidArgumentException;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(OtpChannelInterface::class, function () {
            return $this->makeOtpChannel(
                (string) config('services.otp.primary_channel', 'whatsapp_webjs')
            );
        });

        $this->app->bind(OtpService::class, function () {
            $primaryName = trim((string) config('services.otp.primary_channel', 'whatsapp_webjs'));
            $fallbackName = trim((string) config('services.otp.fallback_channel', ''));

            $primary = $this->makeOtpChannel($primaryName);
            $fallback = ($fallbackName !== '' && $fallbackName !== $primaryName)
                ? $this->makeOtpChannel($fallbackName)
                : null;

            return new OtpService($primary, $fallback);
        });
    }

    public function boot(): void
    {
        Gate::policy(Home::class, HomePolicy::class);

        RateLimiter::for('otp-request', function (Request $request) {
            $phone = $this->normalizedPhoneFromRequest($request);

            return [
                Limit::perMinute(3)->by($request->ip().'|'.$phone),
                Limit::perHour(10)->by($phone !== '' ? $phone : $request->ip()),
            ];
        });

        RateLimiter::for('otp-verify', function (Request $request) {
            $phone = $this->normalizedPhoneFromRequest($request);

            return Limit::perMinute(10)->by($request->ip().'|'.$phone);
        });
    }

    private function makeOtpChannel(string $name): OtpChannelInterface
    {
        return match ($name) {
            'whatsapp_webjs' => new WhatsAppOtpChannel(),
            'email' => new EmailOtpChannel(),
            'log' => new LogOtpChannel(),
            default => throw new InvalidArgumentException("Kanal OTP tidak dikenal: {$name}"),
        };
    }

    private function normalizedPhoneFromRequest(Request $request): string
    {
        $raw = $request->input('phone');

        return is_scalar($raw)
            ? OtpService::normalizePhone((string) $raw)
            : '';
    }
}