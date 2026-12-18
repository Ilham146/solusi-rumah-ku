<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Modules\Payments\Services\BookingInvoiceService;
use App\Modules\Payments\Services\BookingPaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use RuntimeException;

class BookingPaymentController extends Controller
{
    public function __construct(
        private readonly BookingInvoiceService $invoiceService,
        private readonly BookingPaymentService $paymentService,
    ) {}

    public function showInvoice(Request $request, Booking $booking): JsonResponse
    {
        abort_if((int) $booking->customer_id !== (int) $request->user()->id, 403, 'Anda tidak memiliki akses ke pesanan ini.');

        $invoice = $this->invoiceService->ensureInvoiceForCompletedBooking($booking);
        $invoice->load('payments');

        return response()->json([
            'data' => $this->invoiceService->transformInvoice($invoice),
        ]);
    }

    public function store(Request $request, Booking $booking): JsonResponse
    {
        abort_if((int) $booking->customer_id !== (int) $request->user()->id, 403, 'Anda tidak memiliki akses ke pesanan ini.');

        $validated = $request->validate([
            'method' => ['required', 'string', Rule::in(['cash', 'gateway'])],
            'payment_channel' => [
                'nullable',
                'string',
                Rule::in(['qris', 'gopay', 'shopeepay', 'bca_va', 'bni_va', 'bri_va', 'mandiri_va', 'permata_va']),
            ],
        ]);

        try {
            $payment = $this->paymentService->initiatePayment(
                booking: $booking,
                actor: $request->user(),
                method: $validated['method'],
                paymentChannel: $validated['payment_channel'] ?? null,
            );
        } catch (RuntimeException $e) {
            return response()->json([
                'message' => $e->getMessage(),
            ], 502);
        }

        return response()->json([
            'data' => $this->invoiceService->transformPayment($payment),
        ], 201);
    }
}