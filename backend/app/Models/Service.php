<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class Service extends Model
{
    use HasPublicId;
    use SoftDeletes;

    protected $fillable = [
        'public_id',
        'service_category_id',
        'slug',
        'name',
        'description',
        'is_emergency',
        'safety_disclaimer',
        'estimated_duration_min',
        'sort_order',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'is_emergency' => 'boolean',
            'estimated_duration_min' => 'integer',
            'sort_order' => 'integer',
            'is_active' => 'boolean',
        ];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(ServiceCategory::class, 'service_category_id');
    }

    public function pricings(): HasMany
    {
        return $this->hasMany(ServicePricing::class);
    }

    public function activeMakassarPricing(): HasOne
    {
        return $this->hasOne(ServicePricing::class)
            ->where('region_code', 'ID-SN-MKS')
            ->where('is_active', true)
            ->latestOfMany('effective_from');
    }
}
