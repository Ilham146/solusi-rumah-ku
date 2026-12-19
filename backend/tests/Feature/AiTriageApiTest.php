<?php

namespace Tests\Feature;

use App\Models\User;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AiTriageApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config([
            'services.ai_service.enabled' => true,
            'services.ai_service.base_url' => 'http://ai-service:8000',
            'services.ai_service.api_key' => 'secret-ai-key',
            'services.ai_service.timeout_seconds' => 5,
            'services.ai_service.fallback_to_local' => true,
        ]);
    }

    public function test_ai_endpoints_require_auth_and_validate_description(): void
    {
        $this->getJson('/api/v1/ai/status')->assertUnauthorized();
        $this->postJson('/api/v1/ai/triage', ['description' => 'AC bocor'])->assertUnauthorized();
        Sanctum::actingAs($this->createUser(), ['customer:access']);
        $this->postJson('/api/v1/ai/triage', ['description' => 'ab'])->assertUnprocessable();
    }

    public function test_triage_proxies_to_ai_service_and_enriches_catalog(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        Sanctum::actingAs($this->createUser(), ['customer:access']);
        Http::fake([
            'http://ai-service:8000/health' => Http::response(['status' => 'ok', 'engine' => 'heuristic_v1'], 200),
            'http://ai-service:8000/v1/triage' => Http::response([
                'recommended_service_slug' => 'servis-ac',
                'recommended_service_name' => 'Cuci & Servis AC',
                'recommended_category_slug' => 'pendingin-elektronik',
                'is_emergency_recommended' => false,
                'urgency' => 'medium',
                'confidence' => 0.89,
                'needs_clarification' => false,
                'matched_terms' => ['ac', 'bocor', 'kurang dingin'],
                'emergency_signals' => [],
                'safety_advice' => ['Matikan AC sementara.'],
                'suggested_checklist' => ['Sebutkan kapasitas PK AC.'],
                'alternatives' => [['service_slug' => 'pipa-bocor-mampet', 'service_name' => 'Fallback', 'category_slug' => 'air-pipa', 'is_emergency' => false, 'score' => 1, 'matched_terms' => ['bocor']]],
                'engine' => 'heuristic_v1',
                'disclaimer' => 'Triase awal.',
            ], 200),
        ]);

        $this->getJson('/api/v1/ai/status')->assertOk()->assertJsonPath('data.reachable', true)->assertJsonPath('data.engine', 'heuristic_v1');
        $this->postJson('/api/v1/ai/triage', ['description' => 'AC kamar saya bocor air dan kurang dingin', 'has_photos' => false, 'photo_count' => 0])
            ->assertOk()
            ->assertJsonPath('data.source', 'ai_service')
            ->assertJsonPath('data.ai_service_reachable', true)
            ->assertJsonPath('data.available_in_catalog', true)
            ->assertJsonPath('data.recommended_service_slug', 'servis-ac')
            ->assertJsonPath('data.alternatives.0.available_in_catalog', true);

        Http::assertSent(fn ($req) => $req->url() === 'http://ai-service:8000/v1/triage' && $req->hasHeader('X-AI-Service-Key', 'secret-ai-key'));
    }

    public function test_triage_falls_back_locally_when_ai_service_unavailable(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        Sanctum::actingAs($this->createUser(), ['customer:access']);
        Http::fake([
            'http://ai-service:8000/health' => Http::response([], 503),
            'http://ai-service:8000/v1/triage' => Http::response(['detail' => 'down'], 503),
        ]);

        $this->getJson('/api/v1/ai/status')->assertOk()->assertJsonPath('data.reachable', false);
        $this->postJson('/api/v1/ai/triage', ['description' => 'Stopkontak keluar percikan api dan bau hangus'])
            ->assertOk()
            ->assertJsonPath('data.source', 'local_fallback')
            ->assertJsonPath('data.recommended_service_slug', 'sos-korsleting-listrik')
            ->assertJsonPath('data.is_emergency_recommended', true)
            ->assertJsonPath('data.urgency', 'critical');
    }

    public function test_triage_returns_503_when_fallback_disabled_and_service_down(): void
    {
        config(['services.ai_service.fallback_to_local' => false]);
        Sanctum::actingAs($this->createUser(), ['customer:access']);
        Http::fake(['http://ai-service:8000/v1/triage' => Http::response([], 500)]);
        $this->postJson('/api/v1/ai/triage', ['description' => 'AC kamar tidak dingin'])->assertStatus(503);
    }

    private function createUser(): User
    {
        $id = DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => 'AI Test User',
            'email' => 'ai-'.Str::lower(Str::random(6)).'@example.test',
            'phone' => '62816'.rand(1000000, 9999999),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return User::findOrFail($id);
    }
}