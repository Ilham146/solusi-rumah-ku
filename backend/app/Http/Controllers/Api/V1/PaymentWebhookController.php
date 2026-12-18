<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Modules\Payments\Services\BookingPaymentService;
use App\Modules\Payments\Services\PaymentGatewayResolver;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentWebhookController extends Controller
{
    public function __construct(
        private readonly BookingPaymentService $paymentService,
        private readonly PaymentGatewayResolver $gatewayResolver,
    ) {}

    public function midtrans(Request $request): JsonResponse
    {
        $gateway = $this->gatewayResolver->resolve('midtrans');
        $result = $this->paymentService->handleWebhook($gateway, $request->all());

        return response()->json([
            'message' => $result['message'],
            'status' => ($result['payment'] ?? null)?->status,
        ], $result['http_status']);
    }
}