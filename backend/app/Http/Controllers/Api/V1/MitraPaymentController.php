<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Models\BookingPayment;
use App\Models\TechnicianProfile;
use App\Modules\Payments\Services\BookingInvoiceService;
use App\Modules\Payments\Services\BookingPaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MitraPaymentController extends Controller
{
    public function __construct(
        private readonly BookingInvoiceService $invoiceService,
        private readonly BookingPaymentService $paymentService,
    ) {}

    public function showInvoice(Request $request, Booking $booking): JsonResponse
    {
        $this->authorizeAssignedTechnician($request, $booking);

        $invoice = $this->invoiceService->ensureInvoiceForCompletedBooking($booking);
        $invoice->load('payments');

        return response()->json([
            'data' => $this->invoiceService->transformInvoice($invoice),
        ]);
    }

    public function confirmCash(Request $request, Booking $booking, BookingPayment $payment): JsonResponse
    {
        $profile = $this->authorizeAssignedTechnician($request, $booking);
        abort_if((int) $payment->booking_id !== (int) $booking->id, 404, 'Pembayaran tidak ditemukan.');

        $confirmed = $this->paymentService->confirmCashPayment(
            payment: $payment,
            actorType: 'technician',
            actorId: $profile->user_id,
        );

        return response()->json([
            'data' => $this->invoiceService->transformPayment($confirmed),
        ]);
    }

    private function authorizeAssignedTechnician(Request $request, Booking $booking): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');
        abort_if((int) $booking->technician_profile_id !== (int) $profile->id, 403, 'Anda tidak ditugaskan pada pesanan ini.');

        return $profile;
    }
}