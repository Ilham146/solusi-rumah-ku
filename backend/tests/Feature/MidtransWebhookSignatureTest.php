<?php

namespace Tests\Feature;

use App\Modules\Payments\Gateways\MidtransSnapGateway;
use Tests\TestCase;

class MidtransWebhookSignatureTest extends TestCase
{
    public function test_uses_server_key_fallback_when_signature_secret_not_configured(): void
    {
        config([
            'payments.midtrans.server_key' => 'SB-Mid-server-TESTKEY',
            'payments.midtrans.signature_secret_key' => '',
            'payments.midtrans.signature_secret_key_previous' => '',
        ]);

        $gateway = new MidtransSnapGateway();
        $base = [
            'order_id' => 'SRK-PAY-001',
            'status_code' => '200',
            'gross_amount' => '150000.00',
        ];

        $validSig = $this->sign($base, 'SB-Mid-server-TESTKEY');

        $this->assertTrue($gateway->verifyWebhookSignature($base + ['signature_key' => $validSig]));
        $this->assertTrue($gateway->verifyWebhookSignature($base + ['signature_key' => strtoupper($validSig)]));
        $this->assertFalse($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'WRONG')]));
    }

    public function test_uses_signature_secret_key_and_previous_without_server_key_fallback(): void
    {
        config([
            'payments.midtrans.server_key' => 'SB-Mid-server-TESTKEY',
            'payments.midtrans.signature_secret_key' => 'CURRENT-SIG-SECRET',
            'payments.midtrans.signature_secret_key_previous' => 'PREVIOUS-SIG-SECRET',
        ]);

        $gateway = new MidtransSnapGateway();
        $base = [
            'order_id' => 'SRK-PAY-002',
            'status_code' => '200',
            'gross_amount' => '200000.00',
        ];

        $this->assertTrue($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'CURRENT-SIG-SECRET')]));
        $this->assertTrue($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'PREVIOUS-SIG-SECRET')]));
        $this->assertFalse($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'SB-Mid-server-TESTKEY')]));
        $this->assertFalse($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'WRONG')]));
    }

    public function test_previous_only_still_does_not_fallback_to_server_key(): void
    {
        config([
            'payments.midtrans.server_key' => 'SB-Mid-server-TESTKEY',
            'payments.midtrans.signature_secret_key' => '',
            'payments.midtrans.signature_secret_key_previous' => 'PREVIOUS-SIG-SECRET',
        ]);

        $gateway = new MidtransSnapGateway();
        $base = [
            'order_id' => 'SRK-PAY-003',
            'status_code' => '200',
            'gross_amount' => '75000.00',
        ];

        $this->assertTrue($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'PREVIOUS-SIG-SECRET')]));
        $this->assertFalse($gateway->verifyWebhookSignature($base + ['signature_key' => $this->sign($base, 'SB-Mid-server-TESTKEY')]));
    }

    public function test_returns_false_when_all_keys_missing_or_payload_incomplete(): void
    {
        config([
            'payments.midtrans.server_key' => '',
            'payments.midtrans.signature_secret_key' => '',
            'payments.midtrans.signature_secret_key_previous' => '',
        ]);

        $gateway = new MidtransSnapGateway();
        $this->assertFalse($gateway->verifyWebhookSignature([
            'order_id' => 'SRK-PAY-004',
            'status_code' => '200',
            'gross_amount' => '50000.00',
            'signature_key' => 'abc',
        ]));

        config(['payments.midtrans.signature_secret_key' => 'CURRENT-SIG-SECRET']);
        $this->assertFalse($gateway->verifyWebhookSignature([
            'order_id' => 'SRK-PAY-004',
            'status_code' => '200',
            'signature_key' => 'abc',
        ]));
    }

    /**
     * @param array<string, string> $payload
     */
    private function sign(array $payload, string $secret): string
    {
        return hash('sha512', $payload['order_id'].$payload['status_code'].$payload['gross_amount'].$secret);
    }
}