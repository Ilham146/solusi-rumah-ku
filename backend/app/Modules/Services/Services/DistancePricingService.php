<?php

namespace App\Modules\Services\Services;

final readonly class DistancePricingResult
{
    public function __construct(
        public int $straightDistanceM,
        public int $billableDistanceM,
        public int $visitFeeIdr,
        public bool $withinServiceArea,
    ) {}
}

final class DistancePricingService
{
    public function calculateVisitFee(
        int $straightDistanceM,
        int $baseVisitFee,
        int $baseDistanceM,
        int $perKmFee,
        float $roadDistanceFactor,
        int $maxServiceRadiusM,
        int $maxVisitFee,
        int $roundingStep = 1000,
    ): DistancePricingResult {
        $estimatedRoadM = (int) ceil(round($straightDistanceM * $roadDistanceFactor, 4));

        if ($estimatedRoadM > $maxServiceRadiusM) {
            return new DistancePricingResult($straightDistanceM, $estimatedRoadM, 0, false);
        }

        $extraM = max(0, $estimatedRoadM - $baseDistanceM);
        $extraKm = (int) ceil($extraM / 1000);
        $rawFee = $baseVisitFee + ($extraKm * $perKmFee);
        $roundedFee = (int) (ceil($rawFee / $roundingStep) * $roundingStep);
        $finalFee = min($roundedFee, $maxVisitFee);

        return new DistancePricingResult(
            straightDistanceM: $straightDistanceM,
            billableDistanceM: $estimatedRoadM,
            visitFeeIdr: $finalFee,
            withinServiceArea: true,
        );
    }
}