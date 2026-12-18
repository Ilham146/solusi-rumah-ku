<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\BookingOffer;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Services\BookingDispatchService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MitraOfferController extends Controller
{
    public function __construct(
        private readonly BookingDispatchService $dispatchService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);
        $status = (string) $request->query('status', 'sent');

        $query = BookingOffer::query()
            ->with([
                'booking.service.category',
                'booking.homeAddress:id,public_id,home_id,district,city,province',
            ])
            ->where('technician_profile_id', $profile->id)
            ->orderByDesc('created_at');

        if ($status === 'sent') {
            $query->where('status', 'sent')->where('expires_at', '>', now());
        } elseif ($status !== 'all') {
            $query->where('status', $status);
        }

        $offers = $query->limit(50)->get()->map(function (BookingOffer $offer): array {
            $booking = $offer->booking;

            return [
                'public_id' => $offer->public_id,
                'status' => $offer->status,
                'distance_meters' => $offer->distance_meters,
                'offered_visit_fee' => $offer->offered_visit_fee,
                'expires_at' => $offer->expires_at?->toIso8601String(),
                'responded_at' => $offer->responded_at?->toIso8601String(),
                'rejection_reason' => $offer->rejection_reason,
                'booking' => $booking ? [
                    'public_id' => $booking->public_id,
                    'booking_code' => $booking->booking_code,
                    'is_emergency' => $booking->is_emergency,
                    'problem_description' => $booking->problem_description,
                    'scheduled_at' => $booking->scheduled_at?->toIso8601String(),
                    'base_service_fee' => $booking->base_service_fee,
                    'currency' => $booking->currency,
                    'service' => $booking->service ? [
                        'slug' => $booking->service->slug,
                        'name' => $booking->service->name,
                        'category_name' => $booking->service->category?->name,
                    ] : null,
                    // Hanya area umum sebelum tawaran diterima
                    'area' => $booking->homeAddress ? [
                        'district' => $booking->homeAddress->district,
                        'city' => $booking->homeAddress->city,
                        'province' => $booking->homeAddress->province,
                    ] : null,
                ] : null,
            ];
        })->values();

        return response()->json(['data' => $offers]);
    }

    public function accept(Request $request, BookingOffer $offer): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        try {
            $result = $this->dispatchService->acceptOffer($offer, $profile);
        } catch (AuthorizationException $e) {
            return response()->json(['message' => $e->getMessage()], 403);
        }

        if (! $result['ok']) {
            return response()->json([
                'message' => $result['message'] ?? 'Penawaran tidak dapat diterima.',
            ], 422);
        }

        $booking = $result['booking']->load([
            'service.category',
            'customer:id,name,phone',
            'homeAddress:id,public_id,home_id,label,street_address,district,city,province',
            'statusHistories',
        ]);

        return response()->json([
            'data' => [
                'public_id' => $booking->public_id,
                'booking_code' => $booking->booking_code,
                'status' => $booking->status->value,
                'is_emergency' => $booking->is_emergency,
                'distance_meters' => $booking->distance_meters,
                'base_service_fee' => $booking->base_service_fee,
                'visit_fee' => $booking->visit_fee,
                'total_estimated_fee' => $booking->total_estimated_fee,
                'accepted_at' => $booking->accepted_at?->toIso8601String(),
                'customer' => $booking->customer ? [
                    'name' => $booking->customer->name,
                    'phone' => $booking->customer->phone,
                ] : null,
                'address' => $booking->homeAddress ? [
                    'label' => $booking->homeAddress->label,
                    'street_address' => $booking->homeAddress->street_address,
                    'district' => $booking->homeAddress->district,
                    'city' => $booking->homeAddress->city,
                ] : null,
            ],
        ]);
    }

    public function reject(Request $request, BookingOffer $offer): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $validated = $request->validate([
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        try {
            $result = $this->dispatchService->rejectOffer($offer, $profile, $validated['reason'] ?? null);
        } catch (AuthorizationException $e) {
            return response()->json(['message' => $e->getMessage()], 403);
        }

        if (! $result['ok']) {
            return response()->json([
                'message' => $result['message'] ?? 'Penawaran tidak dapat ditolak.',
            ], 422);
        }

        $updated = $result['offer'];

        return response()->json([
            'data' => [
                'public_id' => $updated->public_id,
                'status' => $updated->status,
                'responded_at' => $updated->responded_at?->toIso8601String(),
                'rejection_reason' => $updated->rejection_reason,
            ],
        ]);
    }

    private function resolveProfileOrFail(Request $request): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');

        return $profile;
    }
}