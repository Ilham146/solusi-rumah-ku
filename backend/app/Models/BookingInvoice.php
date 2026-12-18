<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class BookingInvoice extends Model
{
    use HasPublicId;

    protected $fillable = [
        'public_id',
        'invoice_number',
        'booking_id',
        'base_service_fee',
        'visit_fee',
        'adjustment_fee',
        'total_amount',
        'currency',
        'status',
        'issued_at',
        'paid_at',
        'voided_at',
        'notes',
    ];

    protected function casts(): array
    {
        return [
            'base_service_fee' => 'integer',
            'visit_fee' => 'integer',
            'adjustment_fee' => 'integer',
            'total_amount' => 'integer',
            'issued_at' => 'immutable_datetime',
            'paid_at' => 'immutable_datetime',
            'voided_at' => 'immutable_datetime',
        ];
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(BookingPayment::class)->orderByDesc('id');
    }
}