<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TechnicianLocation extends Model
{
    protected $fillable = [
        'technician_profile_id',
        'accuracy_m',
        'recorded_at',
    ];

    protected function casts(): array
    {
        return [
            'accuracy_m' => 'float',
            'recorded_at' => 'immutable_datetime',
        ];
    }

    public function technicianProfile(): BelongsTo
    {
        return $this->belongsTo(TechnicianProfile::class);
    }
}
