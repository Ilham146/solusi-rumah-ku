<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as ClientRequest;
use Illuminate\Mail\Events\MessageSending;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Http;
use Symfony\Component\Mime\Address;
use Tests\TestCase;

class AuthOtpFlowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('services.otp.primary_channel', 'whatsapp_webjs');
        config()->set('services.otp.fallback_channel', 'email');
        config()->set('services.otp.ttl_minutes', 5);
        config()->set('services.otp.max_attempts', 5);
        config()->set('services.wa_gateway.base_url', 'http://wa-gateway:3001');
        config()->set('services.wa_gateway.internal_token', 'test-internal-token');
        config()->set('services.wa_gateway.timeout_seconds', 10);
    }

    public function test_register_verify_me_and_logout_via_whatsapp_gateway(): void
    {
        $capturedCode = null;

        Http::fake([
            'http://wa-gateway:3001/send-otp' => function (ClientRequest $request) use (&$capturedCode) {
                preg_match('/\b(\d{6})\b/', (string) $request['message'], $matches);
                $capturedCode = $matches[1] ?? null;

                return Http::response(['sent' => true], 200);
            },
        ]);

        $registerResp = $this->postJson('/api/v1/auth/register', [
            'name' => 'Rani Test',
            'email' => 'rani@example.test',
            'phone' => '081234567891',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ]);

        $registerResp->assertCreated()
            ->assertJsonPath('channel', 'whatsapp_webjs')
            ->assertJsonPath('user.phone', '6281234567891')
            ->assertJsonPath('user.phone_verified', false);

        $this->assertNotNull($capturedCode);
        $this->assertDatabaseHas('otp_verifications', [
            'purpose' => 'phone_verification',
            'channel' => 'whatsapp_webjs',
            'destination' => '6281234567891',
        ]);

        Http::assertSent(fn (ClientRequest $request) => $request->url() === 'http://wa-gateway:3001/send-otp'
            && $request->hasHeader('Authorization', 'Bearer test-internal-token')
            && $request['phone'] === '6281234567891');

        $verifyResp = $this->postJson('/api/v1/auth/otp/verify', [
            'phone' => '081234567891',
            'purpose' => 'phone_verification',
            'code' => $capturedCode,
            'app_target' => 'customer',
            'platform' => 'android',
            'device_label' => 'PHPUnit',
        ]);

        $verifyResp->assertOk()
            ->assertJsonPath('token_type', 'Bearer')
            ->assertJsonPath('user.phone_verified', true);

        $token = (string) $verifyResp->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('user.email', 'rani@example.test')
            ->assertJsonPath('user.phone_verified', true);

        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertOk();
        $this->assertDatabaseCount('personal_access_tokens', 0);

        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_register_falls_back_to_email_when_whatsapp_gateway_fails(): void
    {
        config()->set('mail.default', 'array');

        $sentEmails = [];
        Event::listen(MessageSending::class, function (MessageSending $event) use (&$sentEmails) {
            $sentEmails[] = [
                'to' => array_map(fn (Address $address) => $address->getAddress(), $event->message->getTo()),
                'body' => (string) $event->message->getTextBody(),
            ];
        });

        Http::fake([
            'http://wa-gateway:3001/send-otp' => Http::response(['error' => 'not_on_whatsapp'], 422),
        ]);

        $this->postJson('/api/v1/auth/register', [
            'name' => 'Siti Test',
            'email' => 'siti@example.test',
            'phone' => '081234567892',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ])->assertCreated()
            ->assertJsonPath('channel', 'email');

        $this->assertCount(1, $sentEmails);
        $this->assertSame(['siti@example.test'], $sentEmails[0]['to']);
        $this->assertDatabaseHas('otp_verifications', [
            'purpose' => 'phone_verification',
            'channel' => 'email',
            'destination' => 'siti@example.test',
        ]);

        preg_match('/\b(\d{6})\b/', $sentEmails[0]['body'], $matches);
        $this->assertNotEmpty($matches[1] ?? null);

        $this->postJson('/api/v1/auth/otp/verify', [
            'phone' => '081234567892',
            'purpose' => 'phone_verification',
            'code' => $matches[1],
        ])->assertOk()
            ->assertJsonPath('user.phone_verified', true);
    }

    public function test_invalid_otp_is_blocked_after_max_attempts(): void
    {
        $capturedCode = null;

        Http::fake([
            'http://wa-gateway:3001/send-otp' => function (ClientRequest $request) use (&$capturedCode) {
                preg_match('/\b(\d{6})\b/', (string) $request['message'], $matches);
                $capturedCode = $matches[1] ?? null;

                return Http::response(['sent' => true], 200);
            },
        ]);

        $this->postJson('/api/v1/auth/register', [
            'name' => 'Andi Test',
            'email' => 'andi@example.test',
            'phone' => '081234567893',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ])->assertCreated();

        $wrongCode = $capturedCode === '000000' ? '111111' : '000000';

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/otp/verify', [
                'phone' => '081234567893',
                'purpose' => 'phone_verification',
                'code' => $wrongCode,
            ])->assertUnprocessable();
        }

        $this->postJson('/api/v1/auth/otp/verify', [
            'phone' => '081234567893',
            'purpose' => 'phone_verification',
            'code' => $capturedCode,
        ])->assertUnprocessable();
    }

    public function test_request_otp_does_not_leak_account_existence(): void
    {
        Http::fake();

        $this->postJson('/api/v1/auth/otp/request', [
            'phone' => '081299999999',
            'purpose' => 'login',
        ])->assertOk()
            ->assertJsonMissingPath('channel')
            ->assertJsonPath('message', 'Jika nomor terdaftar dan aktif, kode OTP telah dikirim.');

        Http::assertNothingSent();
    }

    public function test_register_rejects_case_insensitive_duplicate_email(): void
    {
        Http::fake([
            'http://wa-gateway:3001/send-otp' => Http::response(['sent' => true], 200),
        ]);

        $this->postJson('/api/v1/auth/register', [
            'name' => 'Dina Satu',
            'email' => 'dina@example.test',
            'phone' => '081234567894',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ])->assertCreated();

        $this->postJson('/api/v1/auth/register', [
            'name' => 'Dina Dua',
            'email' => 'Dina@Example.test',
            'phone' => '081234567895',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['email']);
    }
}