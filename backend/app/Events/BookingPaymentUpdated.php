<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class BookingPaymentUpdated implements ShouldBroadcastNow
{
    use Dispatchable;
    use InteractsWithSockets;
    use SerializesModels;

    public function __construct(
        public readonly string $bookingPublicId,
        public readonly string $invoicePublicId,
        public readonly string $invoiceStatus,
        public readonly string $paymentPublicId,
        public readonly string $paymentStatus,
        public readonly string $method,
        public readonly string $provider,
        public readonly int $amount,
        public readonly ?string $confirmedByType = null,
        public readonly ?string $paidAtIso = null,
    ) {}

    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("booking.{$this->bookingPublicId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'booking.payment_updated';
    }

    /**
     * @return array<string, mixed>
     */
    public function broadcastWith(): array
    {
        return [
            'booking_public_id' => $this->bookingPublicId,
            'invoice_public_id' => $this->invoicePublicId,
            'invoice_status' => $this->invoiceStatus,
            'payment_public_id' => $this->paymentPublicId,
            'payment_status' => $this->paymentStatus,
            'method' => $this->method,
            'provider' => $this->provider,
            'amount' => $this->amount,
            'confirmed_by_type' => $this->confirmedByType,
            'paid_at' => $this->paidAtIso,
        ];
    }
}