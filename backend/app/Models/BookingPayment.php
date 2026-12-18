<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class BookingPayment extends Model
{
    use HasPublicId;

    protected $fillable = [
        'public_id',
        'booking_invoice_id',
        'booking_id',
        'initiated_by',
        'method',
        'provider',
        'external_order_id',
        'provider_transaction_id',
        'payment_channel',
        'amount',
        'currency',
        'status',
        'snap_token',
        'payment_url',
        'expires_at',
        'paid_at',
        'confirmed_by_type',
        'confirmed_by_id',
        'metadata',
    ];

    protected function casts(): array
    {
        return [
            'amount' => 'integer',
            'expires_at' => 'immutable_datetime',
            'paid_at' => 'immutable_datetime',
            'metadata' => 'array',
        ];
    }

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(BookingInvoice::class, 'booking_invoice_id');
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    public function initiator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'initiated_by');
    }
}