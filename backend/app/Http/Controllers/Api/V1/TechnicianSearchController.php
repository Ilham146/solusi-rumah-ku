<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Service;
use App\Modules\Technicians\Services\TechnicianSearchService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TechnicianSearchController extends Controller
{
    public function __construct(
        private readonly TechnicianSearchService $searchService,
    ) {}

    public function nearby(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'lat' => ['required', 'numeric', 'between:-90,90'],
            'lng' => ['required', 'numeric', 'between:-180,180'],
            'radius_m' => ['nullable', 'integer', 'min:1000', 'max:50000'],
            'service_slug' => ['nullable', 'string', 'max:100'],
            'emergency_only' => ['nullable', 'in:0,1,true,false'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:50'],
        ]);

        $service = null;
        if (! empty($validated['service_slug'])) {
            $service = Service::query()
                ->where('slug', $validated['service_slug'])
                ->where('is_active', true)
                ->first();

            if ($service === null) {
                return response()->json([
                    'message' => 'Layanan tidak ditemukan atau sedang non-aktif.',
                ], 404);
            }
        }

        $emergencyOnly = $request->boolean('emergency_only') || ($service?->is_emergency ?? false);

        $results = $this->searchService->findNearby(
            latitude: (float) $validated['lat'],
            longitude: (float) $validated['lng'],
            searchRadiusMeters: (int) ($validated['radius_m'] ?? 10000),
            serviceId: $service?->id,
            emergencyOnly: $emergencyOnly,
            limit: (int) ($validated['limit'] ?? 20),
        );

        $payload = $results->map(fn (object $row): array => [
            'public_id' => $row->public_id,
            'name' => $row->name,
            'business_name' => $row->business_name,
            'distance_meters' => (int) $row->distance_meters,
            'service_radius_m' => (int) $row->service_radius_m,
            'accepts_sos' => (bool) $row->accepts_sos,
            'rating_avg' => (float) $row->rating_avg,
            'completed_jobs_count' => (int) $row->completed_jobs_count,
            'location_recorded_at' => $row->recorded_at,
        ])->values();

        return response()->json(['data' => $payload]);
    }
}
