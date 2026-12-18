<?php

namespace App\Modules\Technicians\Services;

use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;

class TechnicianSearchService
{
    /**
     * @return Collection<int, object>
     */
    public function findNearby(
        float $latitude,
        float $longitude,
        int $searchRadiusMeters = 10000,
        ?int $serviceId = null,
        bool $emergencyOnly = false,
        string $regionCode = 'ID-SN-MKS',
        ?int $maxLocationAgeMinutes = null,
        int $limit = 20,
    ): Collection {
        if ($latitude < -90 || $latitude > 90 || $longitude < -180 || $longitude > 180) {
            throw new InvalidArgumentException('Koordinat lokasi tidak valid.');
        }

        if ($searchRadiusMeters <= 0) {
            throw new InvalidArgumentException('Radius pencarian harus lebih besar dari 0 meter.');
        }

        $query = DB::table('technician_profiles as tp')
            ->join('technician_locations as tl', 'tl.technician_profile_id', '=', 'tp.id')
            ->join('users as u', 'u.id', '=', 'tp.user_id')
            ->select([
                'tp.id',
                'tp.public_id',
                'tp.user_id',
                'u.name',
                'tp.business_name',
                'tp.service_radius_m',
                'tp.accepts_sos',
                'tp.rating_avg',
                'tp.completed_jobs_count',
                'tl.recorded_at',
            ])
            ->selectRaw('ST_Y(tl.location::geometry) AS latitude')
            ->selectRaw('ST_X(tl.location::geometry) AS longitude')
            ->selectRaw(
                'ROUND(ST_Distance(tl.location, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography))::int AS distance_meters',
                [$longitude, $latitude],
            )
            ->where('tp.verification_status', 'verified')
            ->where('tp.is_online', true)
            ->whereNull('tp.deleted_at')
            ->whereNull('u.deleted_at')
            ->where('tp.region_code', $regionCode)
            ->whereRaw(
                'ST_DWithin(tl.location, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ?)',
                [$longitude, $latitude, $searchRadiusMeters],
            )
            ->whereRaw(
                'ST_DWithin(tl.location, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, tp.service_radius_m)',
                [$longitude, $latitude],
            );

        if ($serviceId !== null) {
            $query->whereExists(function ($sub) use ($serviceId): void {
                $sub->selectRaw('1')
                    ->from('technician_skills as ts')
                    ->whereColumn('ts.technician_profile_id', 'tp.id')
                    ->where('ts.service_id', $serviceId)
                    ->where('ts.is_active', true);
            });
        }

        if ($emergencyOnly) {
            $query->where('tp.accepts_sos', true);
        }

        if ($maxLocationAgeMinutes !== null) {
            $query->where('tl.recorded_at', '>=', now()->subMinutes($maxLocationAgeMinutes));
        }

        return $query
            ->orderBy('distance_meters')
            ->orderByDesc('tp.rating_avg')
            ->orderByDesc('tp.completed_jobs_count')
            ->limit(max(1, min($limit, 100)))
            ->get();
    }
}
