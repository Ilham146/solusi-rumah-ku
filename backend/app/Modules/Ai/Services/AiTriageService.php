<?php

namespace App\Modules\Ai\Services;

use App\Models\Service;
use Illuminate\Support\Facades\Http;
use RuntimeException;
use Throwable;

class AiTriageService
{
    private const DISCLAIMER = 'Rekomendasi ini dihasilkan secara otomatis sebagai triase awal dan dapat disesuaikan kembali berdasarkan hasil pemeriksaan teknisi di lokasi.';

    /** @return array<string, mixed> */
    public function status(): array
    {
        $enabled = (bool) config('services.ai_service.enabled', true);
        $baseUrl = rtrim((string) config('services.ai_service.base_url', 'http://ai-service:8000'), '/');
        $timeout = max(1, min(10, (int) config('services.ai_service.timeout_seconds', 5)));
        $fallback = (bool) config('services.ai_service.fallback_to_local', true);

        if (! $enabled || $baseUrl === '') {
            return ['enabled' => $enabled, 'reachable' => false, 'engine' => null, 'fallback_to_local' => $fallback];
        }

        try {
            $res = Http::acceptJson()->timeout($timeout)->get($baseUrl.'/health');
            $body = $res->json();
            $ok = $res->successful() && is_array($body) && ($body['status'] ?? null) === 'ok';

            return ['enabled' => true, 'reachable' => $ok, 'engine' => $ok ? ($body['engine'] ?? null) : null, 'fallback_to_local' => $fallback];
        } catch (Throwable) {
            return ['enabled' => true, 'reachable' => false, 'engine' => null, 'fallback_to_local' => $fallback];
        }
    }

    /** @return array<string, mixed> */
    public function triage(string $description, bool $isEmergencyHint = false, bool $hasPhotos = false, int $photoCount = 0): array
    {
        $enabled = (bool) config('services.ai_service.enabled', true);
        $baseUrl = rtrim((string) config('services.ai_service.base_url', 'http://ai-service:8000'), '/');
        $apiKey = trim((string) config('services.ai_service.api_key', ''));
        $timeout = max(1, min(15, (int) config('services.ai_service.timeout_seconds', 5)));
        $fallback = (bool) config('services.ai_service.fallback_to_local', true);

        if ($enabled && $baseUrl !== '') {
            try {
                $req = Http::acceptJson()->timeout($timeout);
                if ($apiKey !== '') {
                    $req = $req->withHeaders(['X-AI-Service-Key' => $apiKey]);
                }
                $res = $req->post($baseUrl.'/v1/triage', [
                    'description' => $description,
                    'is_emergency_hint' => $isEmergencyHint,
                    'has_photos' => $hasPhotos,
                    'photo_count' => max(0, min(10, $photoCount)),
                ]);
                $body = $res->json();
                if ($res->successful() && is_array($body) && is_string($body['recommended_service_slug'] ?? null)) {
                    return $this->enrichWithCatalog($body, 'ai_service', true);
                }
            } catch (Throwable) {
                // Fallback ke aturan lokal bila diizinkan.
            }
        }

        if (! $fallback) {
            throw new RuntimeException('Layanan triase AI sedang tidak tersedia.');
        }

        return $this->enrichWithCatalog($this->runLocalFallback($description, $isEmergencyHint, $hasPhotos, $photoCount), 'local_fallback', false);
    }

    /**
     * @param  array<string, mixed>  $result
     * @return array<string, mixed>
     */
    private function enrichWithCatalog(array $result, string $source, bool $reachable): array
    {
        $recSlug = (string) ($result['recommended_service_slug'] ?? 'tukang-serbaguna');
        $rawAlts = is_array($result['alternatives'] ?? null) ? $result['alternatives'] : [];
        $slugs = [$recSlug];
        foreach ($rawAlts as $alt) {
            if (is_array($alt) && is_string($alt['service_slug'] ?? null)) {
                $slugs[] = $alt['service_slug'];
            }
        }

        $map = Service::query()->whereIn('slug', array_values(array_unique($slugs)))->get(['id', 'slug', 'name', 'is_emergency'])->keyBy('slug');
        $matched = $map->get($recSlug);
        $alts = [];
        foreach ($rawAlts as $alt) {
            if (! is_array($alt) || ! is_string($alt['service_slug'] ?? null)) {
                continue;
            }
            $s = $map->get($alt['service_slug']);
            $alts[] = [
                'service_slug' => $alt['service_slug'],
                'service_name' => $s?->name ?? (string) ($alt['service_name'] ?? $alt['service_slug']),
                'category_slug' => (string) ($alt['category_slug'] ?? ''),
                'is_emergency' => $s !== null ? (bool) $s->is_emergency : (bool) ($alt['is_emergency'] ?? false),
                'score' => (int) ($alt['score'] ?? 0),
                'matched_terms' => array_values(array_filter(is_array($alt['matched_terms'] ?? null) ? $alt['matched_terms'] : [], 'is_string')),
                'available_in_catalog' => $s !== null,
            ];
        }

        return [
            'recommended_service_slug' => $recSlug,
            'recommended_service_name' => $matched?->name ?? (string) ($result['recommended_service_name'] ?? $recSlug),
            'recommended_category_slug' => (string) ($result['recommended_category_slug'] ?? ''),
            'available_in_catalog' => $matched !== null,
            'is_emergency_recommended' => (bool) ($result['is_emergency_recommended'] ?? false),
            'urgency' => (string) ($result['urgency'] ?? 'low'),
            'confidence' => (float) ($result['confidence'] ?? 0.2),
            'needs_clarification' => (bool) ($result['needs_clarification'] ?? false),
            'matched_terms' => array_values(array_filter(is_array($result['matched_terms'] ?? null) ? $result['matched_terms'] : [], 'is_string')),
            'emergency_signals' => array_values(array_filter(is_array($result['emergency_signals'] ?? null) ? $result['emergency_signals'] : [], 'is_string')),
            'safety_advice' => array_values(array_filter(is_array($result['safety_advice'] ?? null) ? $result['safety_advice'] : [], 'is_string')),
            'suggested_checklist' => array_values(array_filter(is_array($result['suggested_checklist'] ?? null) ? $result['suggested_checklist'] : [], 'is_string')),
            'alternatives' => $alts,
            'engine' => (string) ($result['engine'] ?? 'unknown'),
            'source' => $source,
            'ai_service_reachable' => $reachable,
            'disclaimer' => (string) ($result['disclaimer'] ?? self::DISCLAIMER),
        ];
    }

    /** @return array<string, mixed> */
    private function runLocalFallback(string $description, bool $isEmergencyHint, bool $hasPhotos, int $photoCount): array
    {
        $norm = trim((string) preg_replace('/\s+/', ' ', (string) preg_replace('/[^a-z0-9\s]/', ' ', strtolower($description))));
        $signals = [];
        foreach (['percikan api', 'percikan', 'keluar asap', 'bau hangus', 'gosong', 'terbakar', 'korslet', 'konslet', 'korsleting', 'pipa pecah', 'banjir', 'terkunci di luar', 'terkunci di dalam', 'rawan roboh', 'jebol', 'ambrol', 'mati total', 'bocor parah', 'darurat', 'sos'] as $sig) {
            if ($this->hasTerm($sig, $norm)) {
                $signals[] = $sig;
            }
        }

        $rules = [
            ['slug' => 'sos-korsleting-listrik', 'cat' => 'kelistrikan', 'sos' => true, 'terms' => ['percikan api', 'bau hangus', 'gosong', 'korsleting', 'korslet', 'konslet', 'jeglek', 'tersetrum', 'listrik padam', 'terbakar']],
            ['slug' => 'sos-pipa-pecah-banjir', 'cat' => 'air-pipa', 'sos' => true, 'terms' => ['pipa pecah', 'air menyembur', 'banjir', 'kebanjiran', 'bocor deras']],
            ['slug' => 'sos-terkunci-pintu', 'cat' => 'keamanan-akses', 'sos' => true, 'terms' => ['terkunci di luar', 'terkunci di dalam', 'terkunci', 'kunci pintu macet', 'kunci patah']],
            ['slug' => 'sos-atap-jebol-badai', 'cat' => 'bangunan-perbaikan', 'sos' => true, 'terms' => ['atap jebol', 'plafon ambrol', 'rawan roboh', 'bocor parah', 'plafon jebol']],
            ['slug' => 'sos-pompa-air-mati', 'cat' => 'air-pipa', 'sos' => true, 'terms' => ['pompa mati total', 'air mati total', 'pompa air mati', 'air bersih mati']],
            ['slug' => 'servis-ac', 'cat' => 'pendingin-elektronik', 'sos' => false, 'terms' => ['ac', 'freon', 'outdoor', 'indoor', 'pendingin']],
            ['slug' => 'servis-mesin-cuci-kulkas', 'cat' => 'pendingin-elektronik', 'sos' => false, 'terms' => ['mesin cuci', 'kulkas', 'freezer', 'pengering']],
            ['slug' => 'instalasi-listrik', 'cat' => 'kelistrikan', 'sos' => false, 'terms' => ['stopkontak', 'sakelar', 'saklar', 'lampu', 'kabel', 'listrik', 'mcb']],
            ['slug' => 'pipa-bocor-mampet', 'cat' => 'air-pipa', 'sos' => false, 'terms' => ['pipa', 'keran', 'kran', 'saluran', 'mampet', 'wastafel', 'kloset', 'wc']],
            ['slug' => 'pompa-air-toren', 'cat' => 'air-pipa', 'sos' => false, 'terms' => ['toren', 'tandon', 'pompa', 'sanyo', 'pelampung']],
            ['slug' => 'atap-bocor-rembes', 'cat' => 'bangunan-perbaikan', 'sos' => false, 'terms' => ['atap', 'genteng', 'dak', 'talang', 'rembes', 'plafon']],
            ['slug' => 'kunci-pintu-jendela', 'cat' => 'keamanan-akses', 'sos' => false, 'terms' => ['kunci', 'gembok', 'engsel', 'gagang', 'pintu', 'jendela']],
            ['slug' => 'home-cleaning', 'cat' => 'kebersihan', 'sos' => false, 'terms' => ['cleaning', 'bersih rumah', 'bersihkan rumah', 'deep cleaning', 'kotor', 'kerak']],
            ['slug' => 'tukang-serbaguna', 'cat' => 'bangunan-perbaikan', 'sos' => false, 'terms' => ['cat', 'keramik', 'rak', 'gorden', 'lemari', 'furnitur']],
        ];

        $best = null; $bestScore = 0; $bestTerms = [];
        foreach ($rules as $rule) {
            $score = 0; $matched = [];
            foreach ($rule['terms'] as $term) {
                if ($this->hasTerm($term, $norm)) {
                    $score += str_contains($term, ' ') ? 4 : 2;
                    $matched[] = $term;
                }
            }
            if ($rule['sos'] && $score > 0 && $signals !== []) {
                $score += 2;
            }
            if ($score > $bestScore) {
                $bestScore = $score; $best = $rule; $bestTerms = $matched;
            }
        }

        if ($best === null) {
            $slug = 'tukang-serbaguna'; $cat = 'bangunan-perbaikan';
            $isEmergency = $isEmergencyHint || $signals !== []; $confidence = 0.2;
        } else {
            $slug = $best['slug']; $cat = $best['cat']; $isEmergency = $best['sos'] || $isEmergencyHint;
            $map = [
                'instalasi-listrik' => 'sos-korsleting-listrik',
                'pipa-bocor-mampet' => 'sos-pipa-pecah-banjir',
                'pompa-air-toren' => 'sos-pompa-air-mati',
                'atap-bocor-rembes' => 'sos-atap-jebol-badai',
                'kunci-pintu-jendela' => 'sos-terkunci-pintu',
            ];
            if (($isEmergencyHint || $signals !== []) && ! $best['sos'] && isset($map[$slug])) {
                $slug = $map[$slug]; $isEmergency = true;
            }
            $confidence = $bestScore >= 4 ? 0.68 : 0.45;
        }

        $urgency = ($isEmergency && $signals !== []) ? 'critical' : ($isEmergency || $signals !== [] ? 'high' : ($bestScore >= 4 ? 'medium' : 'low'));
        $checklist = ['Sertakan rincian gejala utama di lokasi'];
        if (! $hasPhotos && $photoCount === 0) {
            $checklist[] = 'Lampirkan 1–2 foto kondisi (bila aman) untuk mempercepat diagnosa teknisi';
        }

        return [
            'recommended_service_slug' => $slug,
            'recommended_service_name' => $slug,
            'recommended_category_slug' => $cat,
            'is_emergency_recommended' => $isEmergency,
            'urgency' => $urgency,
            'confidence' => $confidence,
            'needs_clarification' => $confidence < 0.5,
            'matched_terms' => $bestTerms,
            'emergency_signals' => $signals,
            'safety_advice' => [$isEmergency ? 'Amankan area sekitar (putus MCB atau tutup katup air jika aman) dan tunggu teknisi darurat.' : 'Pastikan area kerja mudah dijangkau saat teknisi tiba.'],
            'suggested_checklist' => $checklist,
            'alternatives' => [],
            'engine' => 'laravel_fallback_v1',
            'disclaimer' => self::DISCLAIMER,
        ];
    }

    private function hasTerm(string $term, string $norm): bool
    {
        return (bool) preg_match('/(?<!\w)'.preg_quote($term, '/').'(?!\w)/', $norm);
    }
}