<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class HomeAddress extends Model
{
    protected $fillable = [
        'public_id',
        'home_id',
        'label',
        'street_address',
        'province',
        'city',
        'district',
        'subdistrict',
        'postal_code',
        'is_primary',
    ];

    protected $hidden = ['location'];

    protected function casts(): array
    {
        return [
            'is_primary' => 'boolean',
            'latitude' => 'float',
            'longitude' => 'float',
        ];
    }

    public function scopeWithCoordinates(Builder $query): Builder
    {
        return $query->select([
            'id',
            'public_id',
            'home_id',
            'label',
            'street_address',
            'province',
            'city',
            'district',
            'subdistrict',
            'postal_code',
            'is_primary',
            'created_at',
            'updated_at',
        ])->selectRaw('ST_Y(location::geometry) AS latitude, ST_X(location::geometry) AS longitude');
    }

    public function home(): BelongsTo
    {
        return $this->belongsTo(Home::class);
    }
}