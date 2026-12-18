<?php

namespace App\Modules\Bookings\Services;

use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\BookingStatusHistory;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use Illuminate\Support\Facades\DB;

class BookingStateMachine
{
    /**
     * @param  array<string, mixed>  $metadata
     */
    public function transition(
        Booking $booking,
        BookingStatus $toStatus,
        BookingActorType $actorType,
        ?int $actorId = null,
        ?string $note = null,
        ?int $technicianProfileId = null,
        array $metadata = [],
        bool $dispatchEvents = true,
    ): Booking {
        /** @var array{booking: Booking, from_status: BookingStatus, closed_offer_ids: array<int, int>} $result */
        $result = DB::transaction(function () use (
            $booking,
            $toStatus,
            $actorType,
            $actorId,
            $note,
            $technicianProfileId,
            $metadata,
        ): array {
            /** @var Booking $locked */
            $locked = Booking::query()->whereKey($booking->getKey())->lockForUpdate()->firstOrFail();
            $fromStatus = $locked->status;

            if (! $fromStatus->canTransitionTo($toStatus)) {
                throw new InvalidBookingTransitionException(
                    "Transisi status tidak diizinkan: {$fromStatus->value} -> {$toStatus->value}.",
                );
            }

            if (! $this->actorCanPerform($actorType, $fromStatus, $toStatus)) {
                throw new InvalidBookingTransitionException(
                    "Aktor {$actorType->value} tidak diizinkan mengubah status {$fromStatus->value} -> {$toStatus->value}.",
                );
            }

            if ($toStatus === BookingStatus::Accepted) {
                $assignedTechId = $technicianProfileId ?? $locked->technician_profile_id;
                if ($assignedTechId === null) {
                    throw new InvalidBookingTransitionException(
                        'Booking tidak dapat masuk status accepted tanpa technician_profile_id.',
                    );
                }
                $locked->technician_profile_id = $assignedTechId;
                $locked->accepted_at ??= now();
            }

            match ($toStatus) {
                BookingStatus::InProgress => $locked->started_at ??= now(),
                BookingStatus::Completed => $locked->completed_at ??= now(),
                BookingStatus::Cancelled => (function () use ($locked, $actorType, $actorId, $note): void {
                    $locked->cancelled_at ??= now();
                    $locked->cancelled_by_type = $actorType->value;
                    $locked->cancelled_by_id = $actorId;
                    if ($note !== null) {
                        $locked->cancellation_reason = $note;
                    }
                })(),
                default => null,
            };

            $locked->status = $toStatus;
            $locked->save();

            $closedOfferIds = [];
            if (in_array($toStatus, [BookingStatus::Cancelled, BookingStatus::Expired], true)) {
                $now = now();
                $offerReason = $note ?? ($toStatus === BookingStatus::Expired
                    ? 'Pesanan telah kedaluwarsa.'
                    : 'Pesanan telah dibatalkan.');

                $closedOfferIds = BookingOffer::query()
                    ->where('booking_id', $locked->id)
                    ->where('status', 'sent')
                    ->pluck('id')
                    ->map(static fn ($id): int => (int) $id)
                    ->all();

                if ($closedOfferIds !== []) {
                    BookingOffer::query()
                        ->whereIn('id', $closedOfferIds)
                        ->update([
                            'status' => $toStatus === BookingStatus::Expired ? 'expired' : 'cancelled',
                            'responded_at' => $now,
                            'rejection_reason' => $offerReason,
                            'updated_at' => $now,
                        ]);
                }
            }

            BookingStatusHistory::create([
                'booking_id' => $locked->id,
                'from_status' => $fromStatus->value,
                'to_status' => $toStatus->value,
                'actor_type' => $actorType->value,
                'actor_id' => $actorId,
                'note' => $note,
                'metadata' => $metadata,
                'created_at' => now(),
            ]);

            return [
                'booking' => $locked->refresh(),
                'from_status' => $fromStatus,
                'closed_offer_ids' => $closedOfferIds,
            ];
        });

        if ($dispatchEvents) {
            $dispatcher = app(BookingNotificationDispatcher::class);
            $dispatcher->statusChanged(
                booking: $result['booking'],
                fromStatus: $result['from_status'],
                actorType: $actorType,
                note: $note,
            );
            $dispatcher->offersUpdatedByIds($result['closed_offer_ids']);
        }

        return $result['booking'];
    }

    private function actorCanPerform(
        BookingActorType $actorType,
        BookingStatus $from,
        BookingStatus $to,
    ): bool {
        return match ($actorType) {
            BookingActorType::Admin => true,
            BookingActorType::System => in_array($to, [BookingStatus::Offering, BookingStatus::Expired], true),
            BookingActorType::Customer => $to === BookingStatus::Cancelled && in_array($from, [
                BookingStatus::Pending,
                BookingStatus::Offering,
                BookingStatus::Accepted,
                BookingStatus::EnRoute,
                BookingStatus::Arrived,
            ], true),
            BookingActorType::Technician => match ($to) {
                BookingStatus::Accepted,
                BookingStatus::EnRoute,
                BookingStatus::Arrived,
                BookingStatus::InProgress,
                BookingStatus::Completed => true,
                BookingStatus::Cancelled => in_array($from, [
                    BookingStatus::Accepted,
                    BookingStatus::EnRoute,
                ], true),
                default => false,
            },
        };
    }
}