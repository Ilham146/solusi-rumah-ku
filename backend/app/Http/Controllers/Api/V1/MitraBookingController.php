<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Models\BookingStatusHistory;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingStateMachine;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class MitraBookingController extends Controller
{
    public function __construct(
        private readonly BookingStateMachine $stateMachine,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $query = Booking::query()
            ->with([
                'service.category',
                'customer:id,name,phone',
                'homeAddress:id,public_id,home_id,label,street_address,district,city,province',
            ])
            ->where('technician_profile_id', $profile->id)
            ->latest('accepted_at')
            ->latest('created_at');

        if ($request->filled('status')) {
            $query->where('status', (string) $request->query('status'));
        }

        $perPage = max(1, min((int) $request->query('per_page', 15), 50));
        $paginator = $query->paginate($perPage);

        return response()->json([
            'data' => collect($paginator->items())
                ->map(fn (Booking $booking): array => $this->transformBooking($booking))
                ->values(),
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }

    public function show(Request $request, Booking $booking): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);
        abort_unless($booking->technician_profile_id === $profile->id, 403);

        $booking->load([
            'service.category',
            'customer:id,name,phone',
            'homeAddress:id,public_id,home_id,label,street_address,district,city,province',
            'statusHistories',
        ]);

        return response()->json([
            'data' => $this->transformBooking($booking, includeHistory: true, includeCoordinates: true),
        ]);
    }

    public function updateStatus(Request $request, Booking $booking): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);
        abort_unless($booking->technician_profile_id === $profile->id, 403);

        $validated = $request->validate([
            'status' => ['required', Rule::in(['en_route', 'arrived', 'in_progress', 'completed', 'cancelled'])],
            'note' => ['nullable', 'string', 'max:500', 'required_if:status,cancelled'],
            'final_fee' => ['nullable', 'integer', 'min:0'],
        ]);

        $toStatus = BookingStatus::from($validated['status']);

        try {
            $updated = DB::transaction(function () use ($booking, $profile, $toStatus, $validated): Booking {
                $transitioned = $this->stateMachine->transition(
                    booking: $booking,
                    toStatus: $toStatus,
                    actorType: BookingActorType::Technician,
                    actorId: $profile->user_id,
                    note: $validated['note'] ?? null,
                );

                if ($toStatus === BookingStatus::Completed) {
                    if (array_key_exists('final_fee', $validated) && $validated['final_fee'] !== null) {
                        $transitioned->forceFill(['final_fee' => (int) $validated['final_fee']])->save();
                    }

                    TechnicianProfile::query()
                        ->whereKey($profile->id)
                        ->increment('completed_jobs_count');

                    app(\App\Modules\Payments\Services\BookingInvoiceService::class)
                        ->ensureInvoiceForCompletedBooking($transitioned);
                }

                return $transitioned->refresh();
            });
        } catch (InvalidBookingTransitionException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }

        $updated->load([
            'service.category',
            'customer:id,name,phone',
            'homeAddress:id,public_id,home_id,label,street_address,district,city,province',
            'statusHistories',
        ]);

        return response()->json([
            'data' => $this->transformBooking($updated, includeHistory: true, includeCoordinates: true),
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

    /**
     * @return array<string, mixed>
     */
    private function transformBooking(
        Booking $booking,
        bool $includeHistory = false,
        bool $includeCoordinates = false,
    ): array {
        $payload = [
            'public_id' => $booking->public_id,
            'booking_code' => $booking->booking_code,
            'status' => $booking->status->value,
            'is_emergency' => $booking->is_emergency,
            'problem_description' => $booking->problem_description,
            'scheduled_at' => $booking->scheduled_at?->toIso8601String(),
            'timezone' => $booking->timezone,
            'base_service_fee' => $booking->base_service_fee,
            'visit_fee' => $booking->visit_fee,
            'distance_meters' => $booking->distance_meters,
            'total_estimated_fee' => $booking->total_estimated_fee,
            'final_fee' => $booking->final_fee,
            'currency' => $booking->currency,
            'cancellation_reason' => $booking->cancellation_reason,
            'accepted_at' => $booking->accepted_at?->toIso8601String(),
            'started_at' => $booking->started_at?->toIso8601String(),
            'completed_at' => $booking->completed_at?->toIso8601String(),
            'cancelled_at' => $booking->cancelled_at?->toIso8601String(),
            'service' => $booking->service ? [
                'public_id' => $booking->service->public_id,
                'slug' => $booking->service->slug,
                'name' => $booking->service->name,
                'category_name' => $booking->service->category?->name,
            ] : null,
            'customer' => $booking->customer ? [
                'name' => $booking->customer->name,
                'phone' => $booking->customer->phone,
            ] : null,
            'address' => $booking->homeAddress ? [
                'label' => $booking->homeAddress->label,
                'street_address' => $booking->homeAddress->street_address,
                'district' => $booking->homeAddress->district,
                'city' => $booking->homeAddress->city,
                'province' => $booking->homeAddress->province,
            ] : null,
        ];

        if ($includeCoordinates) {
            $coords = DB::table('bookings')
                ->select([
                    DB::raw('ST_Y(service_location::geometry) AS latitude'),
                    DB::raw('ST_X(service_location::geometry) AS longitude'),
                ])
                ->where('id', $booking->id)
                ->first();

            $payload['service_location'] = $coords ? [
                'latitude' => (float) $coords->latitude,
                'longitude' => (float) $coords->longitude,
            ] : null;
        }

        if ($includeHistory) {
            $mediaService = app(\App\Modules\Media\Services\PrivateMediaService::class);
            $photos = $booking->relationLoaded('photos')
                ? $booking->photos->loadMissing(['uploader:id,name', 'aiTrainingConsents'])
                : $booking->photos()->with(['uploader:id,name', 'aiTrainingConsents'])->orderBy('id')->get();

            $payload['photos'] = $photos
                ->map(fn (\App\Models\BookingPhoto $photo): array => $mediaService->transformBookingPhoto($photo, $booking, 'mitra/bookings'))
                ->values();

            $invoiceService = app(\App\Modules\Payments\Services\BookingInvoiceService::class);
            $invoice = $booking->relationLoaded('invoice')
                ? $booking->invoice
                : $booking->invoice()->with('payments')->first();
            $payload['invoice'] = $invoice !== null ? $invoiceService->transformInvoice($invoice) : null;

            $reviewService = app(\App\Modules\Reviews\Services\BookingReviewService::class);
            $review = $booking->relationLoaded('review')
                ? $booking->review
                : $booking->review()->with('customer:id,name')->first();
            $payload['review'] = $review !== null ? $reviewService->transformReview($review) : null;

            $payload['status_histories'] = $booking->statusHistories
                ->map(fn (BookingStatusHistory $h): array => [
                    'from_status' => $h->from_status,
                    'to_status' => $h->to_status,
                    'actor_type' => $h->actor_type,
                    'note' => $h->note,
                    'created_at' => $h->created_at?->toIso8601String(),
                ])
                ->values();
        }

        return $payload;
    }
}