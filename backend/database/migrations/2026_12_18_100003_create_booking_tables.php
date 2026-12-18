<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('bookings', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('booking_code', 32)->unique();
            $table->foreignId('home_id')->constrained('homes')->restrictOnDelete();
            $table->foreignId('home_address_id')->constrained('home_addresses')->restrictOnDelete();
            $table->foreignId('customer_id')->constrained('users')->restrictOnDelete();
            $table->foreignId('service_id')->constrained('services')->restrictOnDelete();
            $table->foreignId('technician_profile_id')->nullable()->constrained('technician_profiles')->nullOnDelete();
            $table->boolean('is_emergency')->default(false);
            $table->string('status', 32)->default('pending');
            $table->text('problem_description');
            $table->timestampTz('safety_disclaimer_accepted_at')->nullable();
            $table->timestampTz('scheduled_at')->nullable();
            $table->string('timezone', 40)->default('Asia/Makassar');
            $table->unsignedBigInteger('base_service_fee')->default(0);
            $table->unsignedBigInteger('visit_fee')->default(0);
            $table->unsignedInteger('distance_meters')->nullable();
            $table->unsignedBigInteger('total_estimated_fee')->default(0);
            $table->unsignedBigInteger('final_fee')->nullable();
            $table->string('currency', 3)->default('IDR');
            $table->text('cancellation_reason')->nullable();
            $table->string('cancelled_by_type', 16)->nullable();
            $table->unsignedBigInteger('cancelled_by_id')->nullable();
            $table->timestampTz('accepted_at')->nullable();
            $table->timestampTz('started_at')->nullable();
            $table->timestampTz('completed_at')->nullable();
            $table->timestampTz('cancelled_at')->nullable();
            $table->timestampsTz();
            $table->softDeletesTz();

            $table->index(['customer_id', 'status']);
            $table->index(['technician_profile_id', 'status']);
            $table->index(['home_id', 'created_at']);
            $table->index(['is_emergency', 'status']);
        });

        Schema::create('booking_photos', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('booking_id')->constrained('bookings')->cascadeOnDelete();
            $table->foreignId('uploaded_by')->constrained('users')->restrictOnDelete();
            $table->string('photo_type', 24)->default('problem');
            $table->string('object_key');
            $table->string('mime_type', 80)->nullable();
            $table->unsignedInteger('file_size_bytes')->nullable();
            $table->string('caption', 200)->nullable();
            $table->timestampsTz();
        });

        Schema::create('booking_status_histories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('booking_id')->constrained('bookings')->cascadeOnDelete();
            $table->string('from_status', 32)->nullable();
            $table->string('to_status', 32);
            $table->string('actor_type', 16);
            $table->unsignedBigInteger('actor_id')->nullable();
            $table->text('note')->nullable();
            $table->jsonb('metadata')->default('{}');
            $table->timestampTz('created_at')->useCurrent();

            $table->index(['booking_id', 'created_at']);
        });

        Schema::create('booking_offers', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('booking_id')->constrained('bookings')->cascadeOnDelete();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->cascadeOnDelete();
            $table->string('status', 24)->default('sent');
            $table->unsignedInteger('distance_meters')->nullable();
            $table->unsignedBigInteger('offered_visit_fee')->default(0);
            $table->timestampTz('expires_at')->index();
            $table->timestampTz('responded_at')->nullable();
            $table->text('rejection_reason')->nullable();
            $table->timestampsTz();

            $table->unique(['booking_id', 'technician_profile_id']);
        });

        DB::statement('ALTER TABLE bookings ADD COLUMN service_location geography(Point, 4326) NOT NULL');
        DB::statement('CREATE INDEX bookings_service_location_gist ON bookings USING GIST (service_location)');
        DB::statement('ALTER TABLE bookings ADD CONSTRAINT chk_booking_fees_nonneg CHECK (base_service_fee >= 0 AND visit_fee >= 0 AND total_estimated_fee >= 0 AND (final_fee IS NULL OR final_fee >= 0))');
    }

    public function down(): void
    {
        Schema::dropIfExists('booking_offers');
        Schema::dropIfExists('booking_status_histories');
        Schema::dropIfExists('booking_photos');
        Schema::dropIfExists('bookings');
    }
};
