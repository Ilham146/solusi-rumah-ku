<?php

namespace Tests\Feature;

use App\Filament\Resources\AiTrainingConsents\AiTrainingConsentResource;
use App\Filament\Resources\AiTrainingConsents\Pages\ListAiTrainingConsents;
use App\Filament\Resources\ServicePricingRules\Pages\CreateServicePricingRule;
use App\Filament\Resources\ServicePricingRules\Pages\EditServicePricingRule;
use App\Filament\Resources\ServicePricingRules\Pages\ListServicePricingRules;
use App\Models\Admin;
use App\Models\AiTrainingConsent;
use App\Models\ServicePricingRule;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Livewire\Livewire;
use Tests\TestCase;

class FilamentPricingAndConsentTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_manage_service_pricing_rules_and_validation_enforced(): void
    {
        $admin = $this->createAdmin();
        $this->actingAs($admin, 'admin');

        // Validation: max_visit_fee tidak boleh lebih kecil dari base_visit_fee.
        Livewire::test(CreateServicePricingRule::class)
            ->fillForm([
                'region_code' => 'ID-SN-MKS',
                'base_visit_fee' => 50000,
                'max_visit_fee' => 20000,
                'base_distance_m' => 3000,
                'per_km_fee' => 5000,
                'road_distance_factor' => 1.30,
                'max_service_radius_m' => 20000,
                'rounding_step' => 1000,
                'effective_from' => now()->format('Y-m-d H:i'),
                'is_active' => true,
            ])
            ->call('create')
            ->assertHasFormErrors(['max_visit_fee']);

        // Create valid rule.
        Livewire::test(CreateServicePricingRule::class)
            ->fillForm([
                'region_code' => 'ID-SN-MKS',
                'base_visit_fee' => 25000,
                'max_visit_fee' => 120000,
                'base_distance_m' => 4000,
                'per_km_fee' => 6000,
                'road_distance_factor' => 1.35,
                'max_service_radius_m' => 25000,
                'rounding_step' => 1000,
                'effective_from' => now()->format('Y-m-d H:i'),
                'is_active' => true,
            ])
            ->call('create')
            ->assertHasNoFormErrors();

        $rule = ServicePricingRule::query()->where('region_code', 'ID-SN-MKS')->firstOrFail();
        $this->assertSame(25000, $rule->base_visit_fee);
        $this->assertSame(120000, $rule->max_visit_fee);
        $this->assertTrue($rule->is_active);

        // List displays the created rule.
        Livewire::test(ListServicePricingRules::class)
            ->assertCanSeeTableRecords([$rule]);

        // Edit rule.
        Livewire::test(EditServicePricingRule::class, ['record' => $rule->getRouteKey()])
            ->fillForm([
                'base_visit_fee' => 30000,
                'max_visit_fee' => 150000,
                'is_active' => false,
            ])
            ->call('save')
            ->assertHasNoFormErrors();

        $rule->refresh();
        $this->assertSame(30000, $rule->base_visit_fee);
        $this->assertFalse($rule->is_active);
    }

    public function test_ai_training_consent_resource_is_read_only_audit_view(): void
    {
        $admin = $this->createAdmin();
        $user = $this->createUser('ConsentUser');

        $consent = AiTrainingConsent::create([
            'user_id' => $user->id,
            'actor_role' => 'customer',
            'source_type' => AiTrainingConsent::SOURCE_BOOKING_PHOTO,
            'source_id' => 999,
            'consent_version' => AiTrainingConsent::CURRENT_VERSION,
            'is_granted' => true,
            'granted_at' => now(),
            'ip_address' => '127.0.0.1',
        ]);

        $this->actingAs($admin, 'admin');

        $this->assertFalse(AiTrainingConsentResource::canCreate());
        $this->assertFalse(AiTrainingConsentResource::canEdit($consent));
        $this->assertFalse(AiTrainingConsentResource::canDelete($consent));

        Livewire::test(ListAiTrainingConsents::class)
            ->assertCanSeeTableRecords([$consent]);
    }

    private function createAdmin(): Admin
    {
        return Admin::create([
            'name' => 'Admin Test',
            'email' => 'admin-'.Str::lower(Str::random(6)).'@example.test',
            'password' => Hash::make('password123'),
            'is_active' => true,
        ]);
    }

    private function createUser(string $name): User
    {
        $id = DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => $name,
            'email' => Str::lower($name).'-'.Str::lower(Str::random(6)).'@example.test',
            'phone' => '62818'.rand(1000000, 9999999),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return User::findOrFail($id);
    }
}