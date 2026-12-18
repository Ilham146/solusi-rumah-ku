<?php

namespace App\Http\Controllers\Api\V1;

use App\Modules\Bookings\Services\BookingNotificationDispatcher;

use App\Http\Controllers\Controller;
use App\Models\Service;
use App\Models\TechnicianAvailability;
use App\Models\TechnicianProfile;
use App\Models\TechnicianSkill;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;

class MitraProfileController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        $profile = TechnicianProfile::query()
            ->with([
                'skills.service:id,public_id,slug,name,is_emergency',
                'availabilities' => fn ($q) => $q->orderBy('day_of_week')->orderBy('start_time'),
            ])
            ->where('user_id', $request->user()->id)
            ->first();

        if ($profile === null) {
            return response()->json([
                'message' => 'Profil mitra belum terdaftar.',
            ], 404);
        }

        return response()->json([
            'data' => $this->transformProfile($profile),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $user = $request->user();

        if (TechnicianProfile::withTrashed()->where('user_id', $user->id)->exists()) {
            return response()->json([
                'message' => 'Profil mitra sudah terdaftar atau sedang dinonaktifkan.',
            ], 409);
        }

        $validated = $request->validate([
            'business_name' => ['nullable', 'string', 'max:120'],
            'bio' => ['nullable', 'string', 'max:1000'],
            'service_radius_m' => ['nullable', 'integer', 'min:1000', 'max:50000'],
            'accepts_sos' => ['nullable', 'boolean'],
            'region_code' => ['nullable', Rule::in(['ID-SN-MKS'])],
        ]);

        $profile = TechnicianProfile::create([
            'user_id' => $user->id,
            'business_name' => $validated['business_name'] ?? null,
            'bio' => $validated['bio'] ?? null,
            'verification_status' => 'pending',
            'is_online' => false,
            'accepts_sos' => (bool) ($validated['accepts_sos'] ?? false),
            'service_radius_m' => (int) ($validated['service_radius_m'] ?? 10000),
            'region_code' => $validated['region_code'] ?? 'ID-SN-MKS',
        ]);

        $profile->load([
            'skills.service:id,public_id,slug,name,is_emergency',
            'availabilities',
        ]);

        return response()->json([
            'data' => $this->transformProfile($profile),
        ], 201);
    }

    public function update(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $validated = $request->validate([
            'business_name' => ['sometimes', 'nullable', 'string', 'max:120'],
            'bio' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'service_radius_m' => ['sometimes', 'integer', 'min:1000', 'max:50000'],
            'accepts_sos' => ['sometimes', 'boolean'],
            'is_online' => ['sometimes', 'boolean'],
        ]);

        if (($validated['is_online'] ?? false) === true && $profile->verification_status !== 'verified') {
            return response()->json([
                'message' => 'Profil teknisi harus terverifikasi sebelum dapat aktif online.',
            ], 422);
        }

        $profile->fill($validated)->save();
        $profile->load([
            'skills.service:id,public_id,slug,name,is_emergency',
            'availabilities' => fn ($q) => $q->orderBy('day_of_week')->orderBy('start_time'),
        ]);

        return response()->json([
            'data' => $this->transformProfile($profile),
        ]);
    }

    public function syncSkills(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $validated = $request->validate([
            'skills' => ['required', 'array', 'max:30'],
            'skills.*.service_slug' => ['required', 'string', 'max:100', 'distinct'],
            'skills.*.experience_years' => ['nullable', 'integer', 'min:0', 'max:60'],
            'skills.*.is_active' => ['nullable', 'boolean'],
        ]);

        $slugs = collect($validated['skills'])->pluck('service_slug')->all();
        $servicesBySlug = Service::query()
            ->whereIn('slug', $slugs)
            ->where('is_active', true)
            ->get()
            ->keyBy('slug');

        if ($servicesBySlug->count() !== count($slugs)) {
            $missing = array_values(array_diff($slugs, $servicesBySlug->keys()->all()));

            return response()->json([
                'message' => 'Beberapa layanan tidak ditemukan atau non-aktif.',
                'missing_slugs' => $missing,
            ], 422);
        }

        DB::transaction(function () use ($profile, $validated, $servicesBySlug): void {
            $keptIds = [];

            foreach ($validated['skills'] as $item) {
                $service = $servicesBySlug->get($item['service_slug']);
                $keptIds[] = $service->id;

                TechnicianSkill::updateOrCreate(
                    [
                        'technician_profile_id' => $profile->id,
                        'service_id' => $service->id,
                    ],
                    [
                        'experience_years' => (int) ($item['experience_years'] ?? 0),
                        'is_active' => array_key_exists('is_active', $item) ? (bool) $item['is_active'] : true,
                    ],
                );
            }

            TechnicianSkill::query()
                ->where('technician_profile_id', $profile->id)
                ->when($keptIds !== [], fn ($q) => $q->whereNotIn('service_id', $keptIds))
                ->update(['is_active' => false]);
        });

        $skills = TechnicianSkill::query()
            ->with('service:id,public_id,slug,name,is_emergency')
            ->where('technician_profile_id', $profile->id)
            ->where('is_active', true)
            ->get()
            ->map(fn (TechnicianSkill $s): array => [
                'service_slug' => $s->service?->slug,
                'service_name' => $s->service?->name,
                'is_emergency' => (bool) $s->service?->is_emergency,
                'experience_years' => $s->experience_years,
                'is_active' => $s->is_active,
            ])
            ->values();

        return response()->json(['data' => $skills]);
    }

    public function syncAvailability(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $validator = Validator::make($request->all(), [
            'slots' => ['required', 'array', 'max:28'],
            'slots.*.day_of_week' => ['required', 'integer', 'between:1,7'],
            'slots.*.start_time' => ['required', 'date_format:H:i'],
            'slots.*.end_time' => ['required', 'date_format:H:i'],
            'slots.*.is_active' => ['nullable', 'boolean'],
        ]);

        $validator->after(function ($v) use ($request): void {
            $slots = $request->input('slots', []);
            if (! is_array($slots)) {
                return;
            }
            foreach ($slots as $idx => $slot) {
                $start = $slot['start_time'] ?? null;
                $end = $slot['end_time'] ?? null;
                if (is_string($start) && is_string($end) && $end <= $start) {
                    $v->errors()->add("slots.{$idx}.end_time", 'Jam selesai harus lebih besar dari jam mulai.');
                }
            }
        });

        $validated = $validator->validate();

        DB::transaction(function () use ($profile, $validated): void {
            TechnicianAvailability::query()
                ->where('technician_profile_id', $profile->id)
                ->delete();

            foreach ($validated['slots'] as $slot) {
                TechnicianAvailability::create([
                    'technician_profile_id' => $profile->id,
                    'day_of_week' => (int) $slot['day_of_week'],
                    'start_time' => $slot['start_time'].':00',
                    'end_time' => $slot['end_time'].':00',
                    'is_active' => array_key_exists('is_active', $slot) ? (bool) $slot['is_active'] : true,
                ]);
            }
        });

        $slots = TechnicianAvailability::query()
            ->where('technician_profile_id', $profile->id)
            ->orderBy('day_of_week')
            ->orderBy('start_time')
            ->get()
            ->map(fn (TechnicianAvailability $slot): array => [
                'day_of_week' => $slot->day_of_week,
                'start_time' => substr((string) $slot->start_time, 0, 5),
                'end_time' => substr((string) $slot->end_time, 0, 5),
                'is_active' => $slot->is_active,
            ])
            ->values();

        return response()->json(['data' => $slots]);
    }

    public function updateLocation(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $validated = $request->validate([
            'lat' => ['required', 'numeric', 'between:-90,90'],
            'lng' => ['required', 'numeric', 'between:-180,180'],
            'accuracy_m' => ['nullable', 'numeric', 'min:0', 'max:50000'],
        ]);

        $lat = (float) $validated['lat'];
        $lng = (float) $validated['lng'];
        $accuracy = array_key_exists('accuracy_m', $validated) && $validated['accuracy_m'] !== null
            ? (float) $validated['accuracy_m']
            : null;
        $now = now();

        DB::statement(
            <<<'SQL'
            INSERT INTO technician_locations (technician_profile_id, accuracy_m, recorded_at, location, created_at, updated_at)
            VALUES (?, ?, ?, ST_SetSRID(ST_MakePoint(?::double precision, ?::double precision), 4326)::geography, ?, ?)
            ON CONFLICT (technician_profile_id) DO UPDATE SET
                accuracy_m = EXCLUDED.accuracy_m,
                recorded_at = EXCLUDED.recorded_at,
                location = EXCLUDED.location,
                updated_at = EXCLUDED.updated_at
            SQL,
            [$profile->id, $accuracy, $now, $lng, $lat, $now, $now],
        );

        app(BookingNotificationDispatcher::class)->technicianLocationUpdated(
            profile: $profile,
            latitude: $lat,
            longitude: $lng,
            accuracyM: $accuracy,
            recordedAt: $now->toIso8601String(),
        );

        return response()->json([
            'data' => [
                'latitude' => $lat,
                'longitude' => $lng,
                'accuracy_m' => $accuracy,
                'recorded_at' => $now->toIso8601String(),
            ],
        ]);
    }

    private function resolveProfileOrFail(Request $request): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');

        return $profile;
    }

    /**
     * @return array<string, mixed>
     */
    private function transformProfile(TechnicianProfile $profile): array
    {
        $location = DB::table('technician_locations')
            ->select([
                'accuracy_m',
                'recorded_at',
                DB::raw('ST_Y(location::geometry) AS latitude'),
                DB::raw('ST_X(location::geometry) AS longitude'),
            ])
            ->where('technician_profile_id', $profile->id)
            ->first();

        return [
            'public_id' => $profile->public_id,
            'business_name' => $profile->business_name,
            'bio' => $profile->bio,
            'verification_status' => $profile->verification_status,
            'verification_notes' => $profile->verification_notes,
            'verified_at' => $profile->verified_at?->toIso8601String(),
            'is_online' => $profile->is_online,
            'accepts_sos' => $profile->accepts_sos,
            'service_radius_m' => $profile->service_radius_m,
            'region_code' => $profile->region_code,
            'rating_avg' => $profile->rating_avg,
            'completed_jobs_count' => $profile->completed_jobs_count,
            'location' => $location ? [
                'latitude' => (float) $location->latitude,
                'longitude' => (float) $location->longitude,
                'accuracy_m' => $location->accuracy_m !== null ? (float) $location->accuracy_m : null,
                'recorded_at' => $location->recorded_at,
            ] : null,
            'skills' => $profile->skills
                ->where('is_active', true)
                ->map(fn (TechnicianSkill $s): array => [
                    'service_slug' => $s->service?->slug,
                    'service_name' => $s->service?->name,
                    'is_emergency' => (bool) $s->service?->is_emergency,
                    'experience_years' => $s->experience_years,
                ])
                ->values(),
            'availabilities' => $profile->availabilities
                ->map(fn (TechnicianAvailability $slot): array => [
                    'day_of_week' => $slot->day_of_week,
                    'start_time' => substr((string) $slot->start_time, 0, 5),
                    'end_time' => substr((string) $slot->end_time, 0, 5),
                    'is_active' => $slot->is_active,
                ])
                ->values(),
        ];
    }
}