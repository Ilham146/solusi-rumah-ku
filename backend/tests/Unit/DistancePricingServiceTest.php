<?php

namespace Tests\Unit;

use App\Modules\Services\Services\DistancePricingService;
use PHPUnit\Framework\TestCase;

class DistancePricingServiceTest extends TestCase
{
    private DistancePricingService $service;

    protected function setUp(): void
    {
        parent::setUp();
        $this->service = new DistancePricingService();
    }

    public function test_distance_within_base_radius_charges_base_fee(): void
    {
        $result = $this->service->calculateVisitFee(2000, 25000, 3000, 5000, 1.30, 20000, 100000);

        $this->assertTrue($result->withinServiceArea);
        $this->assertSame(2600, $result->billableDistanceM);
        $this->assertSame(25000, $result->visitFeeIdr);
    }

    public function test_distance_above_base_radius_adds_per_km_fee(): void
    {
        // 4000m * 1.30 = 5200m -> extra 2200m -> ceil = 3 km -> 25000 + 15000 = 40000
        $result = $this->service->calculateVisitFee(4000, 25000, 3000, 5000, 1.30, 20000, 100000);

        $this->assertTrue($result->withinServiceArea);
        $this->assertSame(5200, $result->billableDistanceM);
        $this->assertSame(40000, $result->visitFeeIdr);
    }

    public function test_fee_is_capped_at_max_visit_fee(): void
    {
        // 15000m * 1.30 = 19500m -> extra 16500m -> 17 km -> 25000 + 85000 = 110000 -> cap 100000
        $result = $this->service->calculateVisitFee(15000, 25000, 3000, 5000, 1.30, 20000, 100000);

        $this->assertTrue($result->withinServiceArea);
        $this->assertSame(100000, $result->visitFeeIdr);
    }

    public function test_distance_outside_service_radius_is_rejected(): void
    {
        // 16000m * 1.30 = 20800m > 20000m
        $result = $this->service->calculateVisitFee(16000, 25000, 3000, 5000, 1.30, 20000, 100000);

        $this->assertFalse($result->withinServiceArea);
        $this->assertSame(0, $result->visitFeeIdr);
    }
}