<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;

class BookingOfferUpdated implements ShouldBroadcast
{
    use Dispatchable;
    use InteractsWithSockets;

    public function __construct(
        public readonly string $technicianPublicId,
        public readonly string $offerPublicId,
        public readonly string $bookingPublicId,
        public readonly string $status,
        public readonly ?string $reason,
        public readonly string $updatedAt,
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
        return 'offer.updated';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return [
            'offer_public_id' => $this->offerPublicId,
            'booking_public_id' => $this->bookingPublicId,
            'status' => $this->status,
            'reason' => $this->reason,
            'updated_at' => $this->updatedAt,
        ];
    }
}