<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;

class BookingOfferCreated implements ShouldBroadcast
{
    use Dispatchable;
    use InteractsWithSockets;

    public function __construct(
        public readonly string $technicianPublicId,
        public readonly string $offerPublicId,
        public readonly string $bookingPublicId,
        public readonly string $bookingCode,
        public readonly ?string $serviceName,
        public readonly bool $isEmergency,
        public readonly ?int $distanceMeters,
        public readonly int $offeredVisitFee,
        public readonly string $status,
        public readonly string $expiresAt,
    ) {}

    /** @return array<int, PrivateChannel> */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("mitra.{$this->technicianPublicId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'offer.created';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return [
            'offer_public_id' => $this->offerPublicId,
            'booking_public_id' => $this->bookingPublicId,
            'booking_code' => $this->bookingCode,
            'service_name' => $this->serviceName,
            'is_emergency' => $this->isEmergency,
            'distance_meters' => $this->distanceMeters,
            'offered_visit_fee' => $this->offeredVisitFee,
            'status' => $this->status,
            'expires_at' => $this->expiresAt,
        ];
    }
}