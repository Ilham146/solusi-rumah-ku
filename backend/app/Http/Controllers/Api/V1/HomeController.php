<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Home;
use App\Models\HomeMember;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Str;

class HomeController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $homes = Home::query()
            ->whereHas('members', fn ($q) => $q->where('user_id', $request->user()->id))
            ->with([
                'addresses' => fn ($q) => $q->withCoordinates()->orderByDesc('is_primary'),
                'members:id,home_id,user_id,role',
            ])
            ->latest('id')
            ->get();

        return response()->json(['data' => $homes]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'region_code' => ['sometimes', 'string', 'max:16'],
            'timezone' => ['sometimes', 'string', 'max:40'],
            'address.label' => ['required', 'string', 'max:60'],
            'address.street_address' => ['required', 'string', 'max:1000'],
            'address.province' => ['sometimes', 'string', 'max:80'],
            'address.city' => ['sometimes', 'string', 'max:80'],
            'address.district' => ['nullable', 'string', 'max:80'],
            'address.subdistrict' => ['nullable', 'string', 'max:80'],
            'address.postal_code' => ['nullable', 'string', 'max:10'],
            'address.latitude' => ['required', 'numeric', 'between:-90,90'],
            'address.longitude' => ['required', 'numeric', 'between:-180,180'],
        ]);

        $user = $request->user();
        $addr = $validated['address'];

        $home = DB::transaction(function () use ($validated, $addr, $user) {
            $home = Home::create([
                'name' => $validated['name'],
                'region_code' => $validated['region_code'] ?? 'ID-SN-MKS',
                'timezone' => $validated['timezone'] ?? 'Asia/Makassar',
                'created_by' => $user->id,
            ]);

            HomeMember::create([
                'home_id' => $home->id,
                'user_id' => $user->id,
                'role' => 'owner',
                'permissions' => [],
            ]);

            // PostGIS ST_MakePoint menerima urutan (longitude, latitude)
            DB::selectOne(
                'INSERT INTO home_addresses (
                    public_id, home_id, label, street_address,
                    province, city, district, subdistrict, postal_code,
                    is_primary, location, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, true, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, NOW(), NOW())
                RETURNING id',
                [
                    (string) Str::uuid(),
                    $home->id,
                    $addr['label'],
                    $addr['street_address'],
                    $addr['province'] ?? 'Sulawesi Selatan',
                    $addr['city'] ?? 'Makassar',
                    $addr['district'] ?? null,
                    $addr['subdistrict'] ?? null,
                    $addr['postal_code'] ?? null,
                    (float) $addr['longitude'],
                    (float) $addr['latitude'],
                ]
            );

            return $home;
        });

        $home->load([
            'addresses' => fn ($q) => $q->withCoordinates()->orderByDesc('is_primary'),
            'members:id,home_id,user_id,role',
        ]);

        return response()->json(['data' => $home], 201);
    }

    public function show(Home $home): JsonResponse
    {
        Gate::authorize('view', $home);

        $home->load([
            'addresses' => fn ($q) => $q->withCoordinates()->orderByDesc('is_primary'),
            'members:id,home_id,user_id,role',
        ]);

        return response()->json(['data' => $home]);
    }

    public function update(Request $request, Home $home): JsonResponse
    {
        Gate::authorize('update', $home);

        $validated = $request->validate([
            'name' => ['sometimes', 'string', 'max:120'],
            'region_code' => ['sometimes', 'string', 'max:16'],
            'timezone' => ['sometimes', 'string', 'max:40'],
        ]);

        $home->update($validated);
        $home->load([
            'addresses' => fn ($q) => $q->withCoordinates()->orderByDesc('is_primary'),
            'members:id,home_id,user_id,role',
        ]);

        return response()->json(['data' => $home]);
    }

    public function destroy(Home $home): JsonResponse
    {
        Gate::authorize('delete', $home);

        $home->delete();

        return response()->json(['message' => 'Rumah berhasil dihapus.']);
    }
}