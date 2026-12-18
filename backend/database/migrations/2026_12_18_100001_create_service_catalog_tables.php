<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('service_categories', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('slug', 80)->unique();
            $table->string('name', 120);
            $table->text('description')->nullable();
            $table->string('icon', 60)->nullable();
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true)->index();
            $table->timestampsTz();
            $table->softDeletesTz();
        });

        Schema::create('services', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('service_category_id')
                ->constrained('service_categories')
                ->restrictOnDelete();
            $table->string('slug', 100)->unique();
            $table->string('name', 140);
            $table->text('description')->nullable();
            $table->boolean('is_emergency')->default(false);
            $table->text('safety_disclaimer')->nullable();
            $table->unsignedSmallInteger('estimated_duration_min')->default(60);
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestampsTz();
            $table->softDeletesTz();

            $table->index(['is_emergency', 'is_active', 'sort_order']);
        });

        Schema::create('service_pricing', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('service_id')
                ->constrained('services')
                ->cascadeOnDelete();
            $table->string('region_code', 16)->default('ID-SN-MKS');
            $table->string('pricing_model', 24)->default('fixed_base');
            $table->unsignedBigInteger('base_price');
            $table->string('currency', 3)->default('IDR');
            $table->string('unit_label', 40)->default('per kunjungan');
            $table->boolean('is_active')->default(true);
            $table->timestampTz('effective_from');
            $table->timestampsTz();

            $table->index(['service_id', 'region_code', 'is_active']);
        });

        Schema::table('service_pricing_rules', function (Blueprint $table) {
            $table->foreign('service_category_id')
                ->references('id')
                ->on('service_categories')
                ->nullOnDelete();
        });

        DB::statement('ALTER TABLE service_pricing ADD CONSTRAINT chk_service_pricing_nonneg CHECK (base_price >= 0)');
        DB::statement("ALTER TABLE services ADD CONSTRAINT chk_sos_requires_disclaimer CHECK (NOT is_emergency OR (safety_disclaimer IS NOT NULL AND char_length(btrim(safety_disclaimer)) > 0))");
    }

    public function down(): void
    {
        Schema::table('service_pricing_rules', function (Blueprint $table) {
            $table->dropForeign(['service_category_id']);
        });

        Schema::dropIfExists('service_pricing');
        Schema::dropIfExists('services');
        Schema::dropIfExists('service_categories');
    }
};
