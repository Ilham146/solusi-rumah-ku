<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Service;
use App\Models\ServiceCategory;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ServiceCatalogController extends Controller
{
    public function categories(): JsonResponse
    {
        $categories = ServiceCategory::query()
            ->where('is_active', true)
            ->orderBy('sort_order')
            ->orderBy('name')
            ->get()
            ->map(fn (ServiceCategory $category): array => [
                'public_id' => $category->public_id,
                'slug' => $category->slug,
                'name' => $category->name,
                'description' => $category->description,
                'icon' => $category->icon,
                'sort_order' => $category->sort_order,
            ])
            ->values();

        return response()->json(['data' => $categories]);
    }

    public function services(Request $request): JsonResponse
    {
        $query = Service::query()
            ->with(['category', 'activeMakassarPricing'])
            ->where('is_active', true)
            ->whereHas('category', fn ($q) => $q->where('is_active', true));

        if ($request->filled('category')) {
            $slug = (string) $request->query('category');
            $query->whereHas('category', fn ($q) => $q->where('slug', $slug));
        }

        if ($request->has('emergency')) {
            $query->where('is_emergency', $request->boolean('emergency'));
        }

        $services = $query
            ->orderBy('is_emergency')
            ->orderBy('sort_order')
            ->orderBy('name')
            ->get()
            ->map(fn (Service $service): array => $this->transformService($service))
            ->values();

        return response()->json(['data' => $services]);
    }

    public function show(Service $service): JsonResponse
    {
        $service->load(['category', 'activeMakassarPricing']);

        abort_unless($service->is_active && $service->category?->is_active, 404);

        return response()->json([
            'data' => $this->transformService($service),
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function transformService(Service $service): array
    {
        $pricing = $service->activeMakassarPricing;

        return [
            'public_id' => $service->public_id,
            'slug' => $service->slug,
            'name' => $service->name,
            'description' => $service->description,
            'is_emergency' => $service->is_emergency,
            'safety_disclaimer' => $service->safety_disclaimer,
            'estimated_duration_min' => $service->estimated_duration_min,
            'sort_order' => $service->sort_order,
            'category' => $service->category ? [
                'public_id' => $service->category->public_id,
                'slug' => $service->category->slug,
                'name' => $service->category->name,
                'icon' => $service->category->icon,
            ] : null,
            'pricing' => $pricing ? [
                'region_code' => $pricing->region_code,
                'pricing_model' => $pricing->pricing_model,
                'base_price' => $pricing->base_price,
                'currency' => $pricing->currency,
                'unit_label' => $pricing->unit_label,
            ] : null,
        ];
    }
}
