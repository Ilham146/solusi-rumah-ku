<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class TechnicianProfile extends Model
{
    use HasPublicId;
    use SoftDeletes;

    protected $fillable = [
        'public_id',
        'user_id',
        'business_name',
        'bio',
        'verification_status',
        'verification_notes',
        'verified_at',
        'verified_by',
        'is_online',
        'accepts_sos',
        'service_radius_m',
        'region_code',
        'rating_avg',
        'completed_jobs_count',
    ];

    protected function casts(): array
    {
        return [
            'verified_at' => 'immutable_datetime',
            'is_online' => 'boolean',
            'accepts_sos' => 'boolean',
            'service_radius_m' => 'integer',
            'rating_avg' => 'float',
            'completed_jobs_count' => 'integer',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function verifier(): BelongsTo
    {
        return $this->belongsTo(Admin::class, 'verified_by');
    }

    public function documents(): HasMany
    {
        return $this->hasMany(TechnicianDocument::class);
    }

    public function skills(): HasMany
    {
        return $this->hasMany(TechnicianSkill::class);
    }

    public function services(): BelongsToMany
    {
        return $this->belongsToMany(Service::class, 'technician_skills')
            ->withPivot(['is_active', 'experience_years'])
            ->withTimestamps();
    }

    public function availabilities(): HasMany
    {
        return $this->hasMany(TechnicianAvailability::class);
    }

    public function location(): HasOne
    {
        return $this->hasOne(TechnicianLocation::class);
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(BookingReview::class)->orderByDesc('id');
    }

    public function ledgerEntries(): HasMany
    {
        return $this->hasMany(TechnicianLedgerEntry::class)->orderByDesc('id');
    }

    public function payoutRequests(): HasMany
    {
        return $this->hasMany(TechnicianPayoutRequest::class)->orderByDesc('id');
    }
}
