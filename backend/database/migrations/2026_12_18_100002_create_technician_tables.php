<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('technician_profiles', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->string('business_name', 120)->nullable();
            $table->text('bio')->nullable();
            $table->string('verification_status', 24)->default('pending');
            $table->text('verification_notes')->nullable();
            $table->timestampTz('verified_at')->nullable();
            $table->foreignId('verified_by')->nullable()->constrained('admins')->nullOnDelete();
            $table->boolean('is_online')->default(false);
            $table->boolean('accepts_sos')->default(false);
            $table->unsignedInteger('service_radius_m')->default(10000);
            $table->string('region_code', 16)->default('ID-SN-MKS');
            $table->decimal('rating_avg', 3, 2)->default(0.00);
            $table->unsignedInteger('completed_jobs_count')->default(0);
            $table->timestampsTz();
            $table->softDeletesTz();

            $table->index(['region_code', 'verification_status', 'is_online'], 'tech_profiles_dispatch_idx');
        });

        Schema::create('technician_documents', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->cascadeOnDelete();
            $table->string('document_type', 32);
            $table->string('object_key');
            $table->string('status', 24)->default('pending');
            $table->text('rejection_reason')->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('admins')->nullOnDelete();
            $table->timestampTz('reviewed_at')->nullable();
            $table->timestampTz('expires_at')->nullable();
            $table->timestampsTz();

            $table->index(['technician_profile_id', 'document_type', 'status'], 'tech_docs_lookup_idx');
        });

        Schema::create('technician_skills', function (Blueprint $table) {
            $table->id();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->cascadeOnDelete();
            $table->foreignId('service_id')->constrained('services')->cascadeOnDelete();
            $table->boolean('is_active')->default(true);
            $table->unsignedTinyInteger('experience_years')->default(0);
            $table->timestampsTz();

            $table->unique(['technician_profile_id', 'service_id']);
        });

        Schema::create('technician_availability', function (Blueprint $table) {
            $table->id();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->cascadeOnDelete();
            $table->unsignedTinyInteger('day_of_week'); // ISO-8601: 1 = Senin .. 7 = Minggu
            $table->time('start_time');
            $table->time('end_time');
            $table->boolean('is_active')->default(true);
            $table->timestampsTz();

            $table->index(['technician_profile_id', 'day_of_week', 'is_active'], 'tech_avail_lookup_idx');
        });

        Schema::create('technician_locations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('technician_profile_id')->unique()->constrained('technician_profiles')->cascadeOnDelete();
            $table->decimal('accuracy_m', 7, 2)->nullable();
            $table->timestampTz('recorded_at');
            $table->timestampsTz();
        });

        DB::statement('ALTER TABLE technician_profiles ADD CONSTRAINT chk_tech_radius_valid CHECK (service_radius_m >= 1000 AND service_radius_m <= 50000)');
        DB::statement('ALTER TABLE technician_profiles ADD CONSTRAINT chk_tech_rating_valid CHECK (rating_avg >= 0 AND rating_avg <= 5)');
        DB::statement('ALTER TABLE technician_availability ADD CONSTRAINT chk_tech_dow_valid CHECK (day_of_week BETWEEN 1 AND 7)');
        DB::statement('ALTER TABLE technician_availability ADD CONSTRAINT chk_tech_time_order CHECK (end_time > start_time)');
        DB::statement('ALTER TABLE technician_locations ADD COLUMN location geography(Point, 4326) NOT NULL');
        DB::statement('CREATE INDEX technician_locations_location_gist ON technician_locations USING GIST (location)');
    }

    public function down(): void
    {
        Schema::dropIfExists('technician_locations');
        Schema::dropIfExists('technician_availability');
        Schema::dropIfExists('technician_skills');
        Schema::dropIfExists('technician_documents');
        Schema::dropIfExists('technician_profiles');
    }
};
