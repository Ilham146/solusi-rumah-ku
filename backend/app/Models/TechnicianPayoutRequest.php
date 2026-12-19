<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Str;

class TechnicianPayoutRequest extends Model
{
    protected $fillable = [
        'public_id',
        'payout_number',
        'technician_profile_id',
        'requested_by',
        'amount',
        'currency',
        'bank_name',
        'account_number',
        'account_holder_name',
        'status',
        'notes',
        'admin_notes',
        'transfer_reference',
        'reviewed_by',
        'approved_at',
        'paid_at',
        'rejected_at',
        'cancelled_at',
    ];

    protected function casts(): array
    {
        return [
            'amount' => 'integer',
            'approved_at' => 'datetime',
            'paid_at' => 'datetime',
            'rejected_at' => 'datetime',
            'cancelled_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::creating(function (self $model): void {
            if (empty($model->public_id)) {
                $model->public_id = Str::uuid()->toString();
            }
        });
    }

    public function getRouteKeyName(): string
    {
        return 'public_id';
    }

    public function technicianProfile(): BelongsTo
    {
        return $this->belongsTo(TechnicianProfile::class);
    }

    public function requester(): BelongsTo
    {
        return $this->belongsTo(User::class, 'requested_by');
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(Admin::class, 'reviewed_by');
    }

    public function ledgerEntries(): HasMany
    {
        return $this->hasMany(TechnicianLedgerEntry::class, 'payout_request_id');
    }
}