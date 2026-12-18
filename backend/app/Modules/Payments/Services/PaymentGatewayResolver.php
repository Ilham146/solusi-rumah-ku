<?php

namespace App\Modules\Payments\Services;

use App\Modules\Payments\Contracts\PaymentGatewayInterface;
use App\Modules\Payments\Gateways\MidtransSnapGateway;
use App\Modules\Payments\Gateways\MockPaymentGateway;

class PaymentGatewayResolver
{
    public function resolve(?string $driver = null): PaymentGatewayInterface
    {
        $selected = strtolower(trim($driver ?? (string) config('payments.gateway_driver', 'mock')));

        return match ($selected) {
            'midtrans' => app(MidtransSnapGateway::class),
            default => app(MockPaymentGateway::class),
        };
    }
}