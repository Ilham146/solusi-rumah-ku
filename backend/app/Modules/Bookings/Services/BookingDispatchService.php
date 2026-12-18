<?php

namespace App\Modules\Bookings\Services;

use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Services\Services\DistancePricingService;
use App\Modules\Technicians\Services\TechnicianSearchService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class BookingDispatchService
{
    public function __construct(
        private readonly TechnicianSearchService $technicianSearchService,
        private readonly DistancePricingService $distancePricingService,
        private readonly BookingStateMachine $stateMachine,
    ) {}

    /**
     * @return Collection<int, BookingOffer>
     */
    public function dispatchOffers(
        Booking $booking,
        int $maxOffers = 5,
        int $offerTtlMinutes = 5,
        ?int $searchRadiusMeters = null,
    ): Collection {
        $geo = DB::table('bookings')
            ->select([
                'id',
                'service_id',
                'is_emergency',
                DB::raw('ST_Y(service_location::geometry) AS latitude'),
                DB::raw('ST_X(service_location::geometry) AS longitude'),
            ])
            ->where('id', $booking->id)
            ->firstOrFail();

        $service = Service::query()->findOrFail($geo->service_id);
        $home = $booking->home()->first();
        $regionCode = $home?->region_code ?: 'ID-SN-MKS';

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
        $maxRadiusM = $searchRadiusMeters ?? ($rule ? (int) $rule->max_service_radius_m : 20000);
        $maxVisitFee = $rule ? (int) $rule->max_visit_fee : 100000;
        $roundingStep = $rule ? (int) $rule->rounding_step : 1000;

        $nearby = $this->technicianSearchService->findNearby(
            latitude: (float) $geo->latitude,
            longitude: (float) $geo->longitude,
            searchRadiusMeters: $maxRadiusM,
            serviceId: $service->id,
            emergencyOnly: (bool) $geo->is_emergency,
            regionCode: $regionCode,
            limit: $maxOffers,
        );

        $dispatchResult = DB::transaction(function () use (
            $booking,
            $nearby,
            $offerTtlMinutes,
            $baseVisitFee,
            $baseDistanceM,
            $perKmFee,
            $roadFactor,
            $maxRadiusM,
            $maxVisitFee,
            $roundingStep,
        ): array {
            /** @var Booking $locked */
            $locked = Booking::query()->whereKey($booking->getKey())->lockForUpdate()->firstOrFail();

            if (! in_array($locked->status, [BookingStatus::Pending, BookingStatus::Offering], true)) {
                throw new InvalidBookingTransitionException(
                    "Booking dengan status {$locked->status->value} tidak dapat didispatch.",
                );
            }

            if ($nearby->isEmpty()) {
                return [
                    'offers' => collect(),
                    'transitioned_booking' => null,
                    'from_status' => $locked->status,
                ];
            }

            $expiresAt = now()->addMinutes(max(1, $offerTtlMinutes));
            $offers = collect();

            foreach ($nearby as $tech) {
                $pricing = $this->distancePricingService->calculateVisitFee(
                    straightDistanceM: (int) $tech->distance_meters,
                    baseVisitFee: $baseVisitFee,
                    baseDistanceM: $baseDistanceM,
                    perKmFee: $perKmFee,
                    roadDistanceFactor: $roadFactor,
                    maxServiceRadiusM: $maxRadiusM,
                    maxVisitFee: $maxVisitFee,
                    roundingStep: $roundingStep,
                );

                if (! $pricing->withinServiceArea) {
                    continue;
                }

                $offer = BookingOffer::firstOrCreate(
                    [
                        'booking_id' => $locked->id,
                        'technician_profile_id' => (int) $tech->id,
                    ],
                    [
                        'status' => 'sent',
                        'distance_meters' => (int) $tech->distance_meters,
                        'offered_visit_fee' => $pricing->visitFeeIdr,
                        'expires_at' => $expiresAt,
                    ],
                );

                if ($offer->status === 'sent' && ! $offer->expires_at->isPast()) {
                    $offers->push($offer);
                }
            }

            $transitionedBooking = null;
            $fromStatus = $locked->status;
            if ($offers->isNotEmpty() && $locked->status === BookingStatus::Pending) {
                $transitionedBooking = $this->stateMachine->transition(
                    booking: $locked,
                    toStatus: BookingStatus::Offering,
                    actorType: BookingActorType::System,
                    note: 'Penawaran dikirim ke teknisi terdekat.',
                    metadata: ['offers_sent' => $offers->count()],
                    dispatchEvents: false,
                );
            }

            return [
                'offers' => $offers,
                'transitioned_booking' => $transitionedBooking,
                'from_status' => $fromStatus,
            ];
        });

        /** @var Collection<int, BookingOffer> $offers */
        $offers = $dispatchResult['offers'];
        $dispatcher = app(BookingNotificationDispatcher::class);

        if ($dispatchResult['transitioned_booking'] !== null) {
            $dispatcher->statusChanged(
                booking: $dispatchResult['transitioned_booking'],
                fromStatus: $dispatchResult['from_status'],
                actorType: BookingActorType::System,
                note: 'Penawaran dikirim ke teknisi terdekat.',
            );
        }

        $newOfferIds = $offers
            ->filter(static fn (BookingOffer $offer): bool => $offer->wasRecentlyCreated)
            ->pluck('id')
            ->map(static fn ($id): int => (int) $id)
            ->values()
            ->all();

        if ($newOfferIds !== []) {
            $dispatcher->offersCreatedByIds($newOfferIds);
        }

        return $offers;
    }

    /**
     * @return array{ok: bool, message?: string, booking?: Booking}
     *
     * @throws AuthorizationException
     */
    public function acceptOffer(BookingOffer $offer, TechnicianProfile $profile): array
    {
        if ($profile->verification_status !== 'verified') {
            return [
                'ok' => false,
                'message' => 'Akun teknisi belum terverifikasi untuk menerima pesanan.',
            ];
        }

        // Kunci Booking terlebih dahulu lalu BookingOffer agar urutan lock konsisten (anti-deadlock).
        $outcome = DB::transaction(function () use ($offer, $profile): array {
            /** @var Booking $lockedBooking */
            $lockedBooking = Booking::query()
                ->whereKey($offer->booking_id)
                ->lockForUpdate()
                ->firstOrFail();

            /** @var BookingOffer $lockedOffer */
            $lockedOffer = BookingOffer::query()
                ->whereKey($offer->getKey())
                ->lockForUpdate()
                ->firstOrFail();

            if ($lockedOffer->technician_profile_id !== $profile->id) {
                return ['forbidden' => true];
            }

            if ($lockedOffer->status !== 'sent') {
                return [
                    'ok' => false,
                    'message' => 'Penawaran sudah tidak aktif atau telah direspons.',
                ];
            }

            if ($lockedOffer->expires_at->isPast()) {
                $lockedOffer->forceFill(['status' => 'expired'])->save();

                return [
                    'ok' => false,
                    'message' => 'Penawaran sudah kedaluwarsa.',
                ];
            }

            if ($lockedBooking->is_emergency && ! $profile->accepts_sos) {
                return [
                    'ok' => false,
                    'message' => 'Profil teknisi tidak aktif untuk menerima pesanan SOS Rumah.',
                ];
            }

            if (
                $lockedBooking->technician_profile_id !== null
                || ! in_array($lockedBooking->status, [BookingStatus::Pending, BookingStatus::Offering], true)
            ) {
                $lockedOffer->forceFill([
                    'status' => 'cancelled',
                    'responded_at' => now(),
                    'rejection_reason' => 'Pesanan sudah tidak tersedia.',
                ])->save();

                return [
                    'ok' => false,
                    'message' => 'Pesanan sudah diterima teknisi lain atau tidak lagi tersedia.',
                ];
            }

            $fromStatus = $lockedBooking->status;
            $accepted = $this->stateMachine->transition(
                booking: $lockedBooking,
                toStatus: BookingStatus::Accepted,
                actorType: BookingActorType::Technician,
                actorId: $profile->user_id,
                note: 'Penawaran diterima oleh teknisi.',
                technicianProfileId: $profile->id,
                metadata: ['offer_public_id' => $lockedOffer->public_id],
                dispatchEvents: false,
            );

            $visitFee = (int) $lockedOffer->offered_visit_fee;
            $accepted->forceFill([
                'distance_meters' => $lockedOffer->distance_meters ?? $accepted->distance_meters,
                'visit_fee' => $visitFee,
                'total_estimated_fee' => (int) $accepted->base_service_fee + $visitFee,
            ])->save();

            $now = now();
            $lockedOffer->forceFill([
                'status' => 'accepted',
                'responded_at' => $now,
            ])->save();

            $cancelledOfferIds = BookingOffer::query()
                ->where('booking_id', $lockedBooking->id)
                ->where('id', '!=', $lockedOffer->id)
                ->where('status', 'sent')
                ->pluck('id')
                ->map(static fn ($id): int => (int) $id)
                ->all();

            if ($cancelledOfferIds !== []) {
                BookingOffer::query()
                    ->whereIn('id', $cancelledOfferIds)
                    ->update([
                        'status' => 'cancelled',
                        'responded_at' => $now,
                        'rejection_reason' => 'Pesanan telah diterima teknisi lain.',
                        'updated_at' => $now,
                    ]);
            }

            return [
                'ok' => true,
                'booking' => $accepted->refresh(),
                'from_status' => $fromStatus,
                'updated_offer_ids' => array_merge([(int) $lockedOffer->id], $cancelledOfferIds),
            ];
        });

        if (! empty($outcome['forbidden'])) {
            throw new AuthorizationException('Penawaran ini bukan untuk profil teknisi Anda.');
        }

        if (! empty($outcome['ok']) && isset($outcome['booking'])) {
            $dispatcher = app(BookingNotificationDispatcher::class);
            $dispatcher->statusChanged(
                booking: $outcome['booking'],
                fromStatus: $outcome['from_status'],
                actorType: BookingActorType::Technician,
                note: 'Penawaran diterima oleh teknisi.',
            );
            $dispatcher->offersUpdatedByIds($outcome['updated_offer_ids'] ?? []);

            return [
                'ok' => true,
                'booking' => $outcome['booking'],
            ];
        }

        return $outcome;
    }

    /**
     * @return array{ok: bool, message?: string, offer?: BookingOffer}
     *
     * @throws AuthorizationException
     */
    public function rejectOffer(BookingOffer $offer, TechnicianProfile $profile, ?string $reason = null): array
    {
        $outcome = DB::transaction(function () use ($offer, $profile, $reason): array {
            /** @var BookingOffer $lockedOffer */
            $lockedOffer = BookingOffer::query()
                ->whereKey($offer->getKey())
                ->lockForUpdate()
                ->firstOrFail();

            if ($lockedOffer->technician_profile_id !== $profile->id) {
                return ['forbidden' => true];
            }

            if ($lockedOffer->status !== 'sent') {
                return [
                    'ok' => false,
                    'message' => 'Penawaran sudah tidak aktif atau telah direspons.',
                ];
            }

            if ($lockedOffer->expires_at->isPast()) {
                $lockedOffer->forceFill(['status' => 'expired'])->save();

                return [
                    'ok' => false,
                    'message' => 'Penawaran sudah kedaluwarsa.',
                    'expired_offer_id' => (int) $lockedOffer->id,
                ];
            }

            $lockedOffer->forceFill([
                'status' => 'rejected',
                'responded_at' => now(),
                'rejection_reason' => $reason,
            ])->save();

            return [
                'ok' => true,
                'offer' => $lockedOffer->refresh(),
            ];
        });

        if (! empty($outcome['forbidden'])) {
            throw new AuthorizationException('Penawaran ini bukan untuk profil teknisi Anda.');
        }

        $dispatcher = app(BookingNotificationDispatcher::class);
        if (! empty($outcome['expired_offer_id'])) {
            $dispatcher->offersUpdatedByIds([(int) $outcome['expired_offer_id']]);
            unset($outcome['expired_offer_id']);
        } elseif (! empty($outcome['ok']) && isset($outcome['offer'])) {
            $dispatcher->offersUpdatedByIds([(int) $outcome['offer']->id]);
        }

        return $outcome;
    }
}