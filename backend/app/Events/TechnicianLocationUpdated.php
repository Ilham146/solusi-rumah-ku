<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;

class TechnicianLocationUpdated implements ShouldBroadcast
{
    use Dispatchable;
    use InteractsWithSockets;

    public function __construct(
        public readonly string $bookingPublicId,
        public readonly string $technicianProfilePublicId,
        public readonly float $latitude,
        public readonly float $longitude,
        public readonly ?float $accuracyM,
        public readonly string $recordedAt,
    ) {}

    /** @return array<int, PrivateChannel> */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("booking.{$this->bookingPublicId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'technician.location_updated';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return [
            'booking_public_id' => $this->bookingPublicId,
            'technician_profile_public_id' => $this->technicianProfilePublicId,
            'latitude' => $this->latitude,
            'longitude' => $this->longitude,
            'accuracy_m' => $this->accuracyM,
            'recorded_at' => $this->recordedAt,
        ];
    }
}