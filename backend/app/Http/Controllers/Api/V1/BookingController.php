<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Jobs\DispatchBookingOffersJob;
use App\Models\Booking;
use App\Models\BookingStatusHistory;
use App\Models\Home;
use App\Models\Service;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingStateMachine;
use App\Modules\Services\Services\DistancePricingService;
use App\Modules\Technicians\Services\TechnicianSearchService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Str;

class BookingController extends Controller
{
    public function __construct(
        private readonly DistancePricingService $distancePricingService,
        private readonly TechnicianSearchService $technicianSearchService,
        private readonly BookingStateMachine $stateMachine,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $query = Booking::query()
            ->with([
                'service.category',
                'home:id,public_id,name,region_code,timezone',
                'homeAddress:id,public_id,home_id,label,street_address,district,city',
                'technicianProfile.user:id,name',
            ])
            ->where('customer_id', $request->user()->id)
            ->latest('created_at');

        if ($request->filled('status')) {
            $query->where('status', (string) $request->query('status'));
        }

        if ($request->has('emergency')) {
            $query->where('is_emergency', $request->boolean('emergency'));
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

    public function estimate(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'home_public_id' => ['required', 'uuid'],
            'home_address_public_id' => ['nullable', 'uuid'],
            'service_slug' => ['required', 'string', 'max:100'],
        ]);

        [$home, $address, $service] = $this->resolveBookingContext(
            $request,
            $validated['home_public_id'],
            $validated['home_address_public_id'] ?? null,
            $validated['service_slug'],
        );

        $quote = $this->buildQuote($home, $address, $service);

        return response()->json([
            'data' => [
                'service_slug' => $service->slug,
                'is_emergency' => $service->is_emergency,
                'safety_disclaimer' => $service->safety_disclaimer,
                'base_service_fee' => $quote['base_service_fee'],
                'visit_fee' => $quote['visit_fee'],
                'distance_meters' => $quote['distance_meters'],
                'billable_distance_meters' => $quote['billable_distance_meters'],
                'total_estimated_fee' => $quote['within_service_area']
                    ? $quote['base_service_fee'] + $quote['visit_fee']
                    : null,
                'within_service_area' => $quote['within_service_area'],
                'nearby_technicians_count' => $quote['nearby_technicians_count'],
                'currency' => 'IDR',
            ],
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'home_public_id' => ['required', 'uuid'],
            'home_address_public_id' => ['nullable', 'uuid'],
            'service_slug' => ['required', 'string', 'max:100'],
            'problem_description' => ['required', 'string', 'min:5', 'max:2000'],
            'scheduled_at' => ['nullable', 'date'],
            'safety_disclaimer_accepted' => ['nullable', 'boolean'],
        ]);

        [$home, $address, $service] = $this->resolveBookingContext(
            $request,
            $validated['home_public_id'],
            $validated['home_address_public_id'] ?? null,
            $validated['service_slug'],
        );

        if ($service->is_emergency && ! $request->boolean('safety_disclaimer_accepted')) {
            return response()->json([
                'message' => 'Harap setujui disclaimer keselamatan sebelum memesan layanan SOS Rumah.',
                'safety_disclaimer' => $service->safety_disclaimer,
                'errors' => [
                    'safety_disclaimer_accepted' => ['Disclaimer keselamatan wajib disetujui untuk layanan SOS.'],
                ],
            ], 422);
        }

        $quote = $this->buildQuote($home, $address, $service);
        if (! $quote['within_service_area']) {
            return response()->json([
                'message' => 'Alamat berada di luar radius jangkauan layanan.',
            ], 422);
        }

        $user = $request->user();
        $now = now();
        $lngSql = sprintf('%.8F', (float) $address->longitude);
        $latSql = sprintf('%.8F', (float) $address->latitude);

        $bookingId = DB::transaction(function () use (
            $home,
            $address,
            $service,
            $user,
            $validated,
            $quote,
            $now,
            $lngSql,
            $latSql,
        ): int {
            $bookingCode = 'SRK-'.now('Asia/Makassar')->format('Ymd').'-'.Str::upper(Str::random(6));

            $id = DB::table('bookings')->insertGetId([
                'public_id' => (string) Str::uuid(),
                'booking_code' => $bookingCode,
                'home_id' => $home->id,
                'home_address_id' => $address->id,
                'customer_id' => $user->id,
                'service_id' => $service->id,
                'is_emergency' => $service->is_emergency,
                'status' => BookingStatus::Pending->value,
                'problem_description' => $validated['problem_description'],
                'safety_disclaimer_accepted_at' => $service->is_emergency ? $now : null,
                'scheduled_at' => $validated['scheduled_at'] ?? null,
                'timezone' => $home->timezone ?: 'Asia/Makassar',
                'base_service_fee' => $quote['base_service_fee'],
                'visit_fee' => $quote['visit_fee'],
                'distance_meters' => $quote['distance_meters'],
                'total_estimated_fee' => $quote['base_service_fee'] + $quote['visit_fee'],
                'currency' => 'IDR',
                'service_location' => DB::raw("ST_SetSRID(ST_MakePoint({$lngSql}, {$latSql}), 4326)::geography"),
                'created_at' => $now,
                'updated_at' => $now,
            ]);

            BookingStatusHistory::create([
                'booking_id' => $id,
                'from_status' => null,
                'to_status' => BookingStatus::Pending->value,
                'actor_type' => BookingActorType::Customer->value,
                'actor_id' => $user->id,
                'note' => 'Booking dibuat oleh pelanggan.',
                'metadata' => [
                    'nearby_technicians_count' => $quote['nearby_technicians_count'],
                ],
                'created_at' => $now,
            ]);

            return $id;
        });

        $booking = Booking::query()
            ->with([
                'service.category',
                'home:id,public_id,name,region_code,timezone',
                'homeAddress:id,public_id,home_id,label,street_address,district,city',
                'technicianProfile.user:id,name',
                'statusHistories',
            ])
            ->findOrFail($bookingId);

        $payload = $this->transformBooking($booking, includeHistory: true);

        DispatchBookingOffersJob::dispatch(
            bookingId: $booking->id,
            maxOffers: 5,
            offerTtlMinutes: $service->is_emergency ? 3 : 5,
        )
            ->onQueue($service->is_emergency ? 'high' : 'default')
            ->afterCommit();

        return response()->json([
            'data' => $payload,
        ], 201);
    }

    public function show(Request $request, Booking $booking): JsonResponse
    {
        abort_unless(Gate::forUser($request->user())->allows('view', $booking), 403);

        $booking->load([
            'service.category',
            'home:id,public_id,name,region_code,timezone',
            'homeAddress:id,public_id,home_id,label,street_address,district,city',
            'technicianProfile.user:id,name',
            'statusHistories',
        ]);

        return response()->json([
            'data' => $this->transformBooking($booking, includeHistory: true),
        ]);
    }

    public function cancel(Request $request, Booking $booking): JsonResponse
    {
        abort_unless(Gate::forUser($request->user())->allows('cancel', $booking), 403);

        $validated = $request->validate([
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        try {
            $updated = $this->stateMachine->transition(
                booking: $booking,
                toStatus: BookingStatus::Cancelled,
                actorType: BookingActorType::Customer,
                actorId: $request->user()->id,
                note: $validated['reason'] ?? 'Dibatalkan oleh pelanggan.',
            );
        } catch (InvalidBookingTransitionException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }

        $updated->load([
            'service.category',
            'home:id,public_id,name,region_code,timezone',
            'homeAddress:id,public_id,home_id,label,street_address,district,city',
            'technicianProfile.user:id,name',
            'statusHistories',
        ]);

        return response()->json([
            'data' => $this->transformBooking($updated, includeHistory: true),
        ]);
    }

    /**
     * @return array{0: Home, 1: object, 2: Service}
     */
    private function resolveBookingContext(
        Request $request,
        string $homePublicId,
        ?string $addressPublicId,
        string $serviceSlug,
    ): array {
        $home = Home::query()->where('public_id', $homePublicId)->firstOrFail();
        abort_unless(Gate::forUser($request->user())->allows('view', $home), 403);

        $addressQuery = DB::table('home_addresses')
            ->select([
                'id',
                'public_id',
                'home_id',
                'label',
                'street_address',
                DB::raw('ST_Y(location::geometry) AS latitude'),
                DB::raw('ST_X(location::geometry) AS longitude'),
            ])
            ->where('home_id', $home->id);

        if ($addressPublicId !== null) {
            $address = $addressQuery->where('public_id', $addressPublicId)->first();
            abort_if($address === null, 404, 'Alamat tidak ditemukan pada rumah ini.');
        } else {
            $address = $addressQuery->orderByDesc('is_primary')->orderBy('id')->first();
            abort_if($address === null, 422, 'Rumah belum memiliki alamat terdaftar.');
        }

        $service = Service::query()
            ->with(['category', 'activeMakassarPricing'])
            ->where('slug', $serviceSlug)
            ->where('is_active', true)
            ->whereHas('category', fn ($q) => $q->where('is_active', true))
            ->firstOrFail();

        return [$home, $address, $service];
    }

    /**
     * @return array{base_service_fee: int, visit_fee: int, distance_meters: ?int, billable_distance_meters: ?int, within_service_area: bool, nearby_technicians_count: int}
     */
    private function buildQuote(Home $home, object $address, Service $service): array
    {
        $regionCode = $home->region_code ?: 'ID-SN-MKS';

        $rule = DB::table('service_pricing_rules')
            ->where('region_code', $regionCode)
            ->where('is_active', true)
            ->where(function ($q) use ($service): void {
                $q->where('service_category_id', $service->service_category_id)
                    ->orWhereNull('service_category_id');
            })
            ->orderByRaw('service_category_id IS NULL ASC')
            ->orderByDesc('effective_from')
            ->first();

        $baseVisitFee = $rule ? (int) $rule->base_visit_fee : 20000;
        $baseDistanceM = $rule ? (int) $rule->base_distance_m : 3000;
        $perKmFee = $rule ? (int) $rule->per_km_fee : 5000;
        $roadFactor = $rule ? (float) $rule->road_distance_factor : 1.30;
        $maxRadiusM = $rule ? (int) $rule->max_service_radius_m : 20000;
        $maxVisitFee = $rule ? (int) $rule->max_visit_fee : 100000;
        $roundingStep = $rule ? (int) $rule->rounding_step : 1000;

        $nearby = $this->technicianSearchService->findNearby(
            latitude: (float) $address->latitude,
            longitude: (float) $address->longitude,
            searchRadiusMeters: $maxRadiusM,
            serviceId: $service->id,
            emergencyOnly: $service->is_emergency,
            regionCode: $regionCode,
            limit: 20,
        );

        $baseServiceFee = (int) ($service->activeMakassarPricing?->base_price ?? 0);

        if ($nearby->isEmpty()) {
            return [
                'base_service_fee' => $baseServiceFee,
                'visit_fee' => $baseVisitFee,
                'distance_meters' => null,
                'billable_distance_meters' => null,
                'within_service_area' => true,
                'nearby_technicians_count' => 0,
            ];
        }

        $nearestDistanceM = (int) $nearby->first()->distance_meters;
        $result = $this->distancePricingService->calculateVisitFee(
            straightDistanceM: $nearestDistanceM,
            baseVisitFee: $baseVisitFee,
            baseDistanceM: $baseDistanceM,
            perKmFee: $perKmFee,
            roadDistanceFactor: $roadFactor,
            maxServiceRadiusM: $maxRadiusM,
            maxVisitFee: $maxVisitFee,
            roundingStep: $roundingStep,
        );

        return [
            'base_service_fee' => $baseServiceFee,
            'visit_fee' => $result->visitFeeIdr,
            'distance_meters' => $result->straightDistanceM,
            'billable_distance_meters' => $result->billableDistanceM,
            'within_service_area' => $result->withinServiceArea,
            'nearby_technicians_count' => $nearby->count(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function transformBooking(Booking $booking, bool $includeHistory = false): array
    {
        $payload = [
            'public_id' => $booking->public_id,
            'booking_code' => $booking->booking_code,
            'status' => $booking->status->value,
            'is_emergency' => $booking->is_emergency,
            'problem_description' => $booking->problem_description,
            'safety_disclaimer_accepted_at' => $booking->safety_disclaimer_accepted_at?->toIso8601String(),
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
            'created_at' => $booking->created_at?->toIso8601String(),
            'service' => $booking->service ? [
                'public_id' => $booking->service->public_id,
                'slug' => $booking->service->slug,
                'name' => $booking->service->name,
                'category_name' => $booking->service->category?->name,
            ] : null,
            'home' => $booking->home ? [
                'public_id' => $booking->home->public_id,
                'name' => $booking->home->name,
            ] : null,
            'address' => $booking->homeAddress ? [
                'public_id' => $booking->homeAddress->public_id,
                'label' => $booking->homeAddress->label,
                'street_address' => $booking->homeAddress->street_address,
            ] : null,
            'technician' => $booking->technicianProfile ? [
                'public_id' => $booking->technicianProfile->public_id,
                'name' => $booking->technicianProfile->user?->name,
                'business_name' => $booking->technicianProfile->business_name,
                'rating_avg' => $booking->technicianProfile->rating_avg,
            ] : null,
        ];

        if ($includeHistory) {
            $mediaService = app(\App\Modules\Media\Services\PrivateMediaService::class);
            $photos = $booking->relationLoaded('photos')
                ? $booking->photos->loadMissing(['uploader:id,name', 'aiTrainingConsents'])
                : $booking->photos()->with(['uploader:id,name', 'aiTrainingConsents'])->orderBy('id')->get();

            $payload['photos'] = $photos
                ->map(fn (\App\Models\BookingPhoto $photo): array => $mediaService->transformBookingPhoto($photo, $booking, 'bookings'))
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