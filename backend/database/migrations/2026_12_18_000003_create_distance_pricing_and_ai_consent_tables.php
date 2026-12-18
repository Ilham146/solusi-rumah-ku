<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('service_pricing_rules', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('region_code', 16)->default('ID-SN-MKS');
            $table->unsignedBigInteger('service_category_id')->nullable();
            $table->unsignedBigInteger('base_visit_fee');
            $table->unsignedInteger('base_distance_m')->default(3000);
            $table->unsignedBigInteger('per_km_fee');
            $table->decimal('road_distance_factor', 4, 2)->default(1.30);
            $table->unsignedInteger('max_service_radius_m')->default(20000);
            $table->unsignedBigInteger('max_visit_fee');
            $table->unsignedBigInteger('rounding_step')->default(1000);
            $table->boolean('is_active')->default(true);
            $table->timestampTz('effective_from');
            $table->timestampsTz();
            $table->index(['region_code', 'service_category_id', 'is_active']);
        });

        Schema::create('ai_training_consents', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('actor_role', 16);
            $table->string('source_type', 32);
            $table->unsignedBigInteger('source_id');
            $table->string('consent_version', 16);
            $table->boolean('is_granted');
            $table->timestampTz('granted_at')->nullable();
            $table->timestampTz('revoked_at')->nullable();
            $table->ipAddress('ip_address')->nullable();
            $table->timestampsTz();
            $table->unique(['source_type', 'source_id', 'user_id']);
        });

        DB::statement('ALTER TABLE service_pricing_rules ADD CONSTRAINT chk_pricing_fees_nonneg CHECK (base_visit_fee >= 0 AND per_km_fee >= 0 AND max_visit_fee >= base_visit_fee)');
        DB::statement('ALTER TABLE service_pricing_rules ADD CONSTRAINT chk_road_factor_valid CHECK (road_distance_factor >= 1.00 AND road_distance_factor <= 2.50)');
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_training_consents');
        Schema::dropIfExists('service_pricing_rules');
    }
};