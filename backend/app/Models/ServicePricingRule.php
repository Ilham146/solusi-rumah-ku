<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ServicePricingRule extends Model
{
    use HasPublicId;

    protected $table = 'service_pricing_rules';

    protected $fillable = [
        'public_id',
        'region_code',
        'service_category_id',
        'base_visit_fee',
        'base_distance_m',
        'per_km_fee',
        'road_distance_factor',
        'max_service_radius_m',
        'max_visit_fee',
        'rounding_step',
        'is_active',
        'effective_from',
    ];

    protected function casts(): array
    {
        return [
            'service_category_id' => 'integer',
            'base_visit_fee' => 'integer',
            'base_distance_m' => 'integer',
            'per_km_fee' => 'integer',
            'road_distance_factor' => 'decimal:2',
            'max_service_radius_m' => 'integer',
            'max_visit_fee' => 'integer',
            'rounding_step' => 'integer',
            'is_active' => 'boolean',
            'effective_from' => 'immutable_datetime',
        ];
    }

    public function serviceCategory(): BelongsTo
    {
        return $this->belongsTo(ServiceCategory::class, 'service_category_id');
    }
}