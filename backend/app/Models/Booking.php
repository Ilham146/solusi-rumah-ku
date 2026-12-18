<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use App\Modules\Bookings\Enums\BookingStatus;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class Booking extends Model
{
    use HasPublicId;
    use SoftDeletes;

    protected $fillable = [
        'public_id',
        'booking_code',
        'home_id',
        'home_address_id',
        'customer_id',
        'service_id',
        'technician_profile_id',
        'is_emergency',
        'status',
        'problem_description',
        'safety_disclaimer_accepted_at',
        'scheduled_at',
        'timezone',
        'base_service_fee',
        'visit_fee',
        'distance_meters',
        'total_estimated_fee',
        'final_fee',
        'currency',
        'cancellation_reason',
        'cancelled_by_type',
        'cancelled_by_id',
        'accepted_at',
        'started_at',
        'completed_at',
        'cancelled_at',
    ];

    protected function casts(): array
    {
        return [
            'status' => BookingStatus::class,
            'is_emergency' => 'boolean',
            'safety_disclaimer_accepted_at' => 'immutable_datetime',
            'scheduled_at' => 'immutable_datetime',
            'base_service_fee' => 'integer',
            'visit_fee' => 'integer',
            'distance_meters' => 'integer',
            'total_estimated_fee' => 'integer',
            'final_fee' => 'integer',
            'accepted_at' => 'immutable_datetime',
            'started_at' => 'immutable_datetime',
            'completed_at' => 'immutable_datetime',
            'cancelled_at' => 'immutable_datetime',
        ];
    }

    public function home(): BelongsTo
    {
        return $this->belongsTo(Home::class);
    }

    public function homeAddress(): BelongsTo
    {
        return $this->belongsTo(HomeAddress::class);
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }

    public function technicianProfile(): BelongsTo
    {
        return $this->belongsTo(TechnicianProfile::class);
    }

    public function photos(): HasMany
    {
        return $this->hasMany(BookingPhoto::class);
    }

    public function statusHistories(): HasMany
    {
        return $this->hasMany(BookingStatusHistory::class)->orderBy('id');
    }

    public function offers(): HasMany
    {
        return $this->hasMany(BookingOffer::class);
    }

    public function invoice(): HasOne
    {
        return $this->hasOne(BookingInvoice::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(BookingPayment::class)->orderByDesc('id');
    }

    public function review(): HasOne
    {
        return $this->hasOne(BookingReview::class);
    }
}
