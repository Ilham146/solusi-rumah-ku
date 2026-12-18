<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;

class BookingStatusChanged implements ShouldBroadcast
{
    use Dispatchable;
    use InteractsWithSockets;

    public function __construct(
        public readonly string $bookingPublicId,
        public readonly string $bookingCode,
        public readonly ?string $fromStatus,
        public readonly string $toStatus,
        public readonly string $statusLabel,
        public readonly string $actorType,
        public readonly ?string $technicianProfilePublicId,
        public readonly int $totalEstimatedFee,
        public readonly ?int $finalFee,
        public readonly ?string $note,
        public readonly string $occurredAt,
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
        return 'booking.status_changed';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return [
            'booking_public_id' => $this->bookingPublicId,
            'booking_code' => $this->bookingCode,
            'from_status' => $this->fromStatus,
            'to_status' => $this->toStatus,
            'status_label' => $this->statusLabel,
            'actor_type' => $this->actorType,
            'technician_profile_public_id' => $this->technicianProfilePublicId,
            'total_estimated_fee' => $this->totalEstimatedFee,
            'final_fee' => $this->finalFee,
            'note' => $this->note,
            'occurred_at' => $this->occurredAt,
        ];
    }
}