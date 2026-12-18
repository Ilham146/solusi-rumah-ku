<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('name');
            $table->string('email')->unique();
            $table->string('phone', 20)->unique();
            $table->string('password');
            $table->string('status', 24)->default('active')->index();
            $table->timestampTz('email_verified_at')->nullable();
            $table->timestampTz('phone_verified_at')->nullable();
            $table->rememberToken();
            $table->timestampsTz();
            $table->softDeletesTz();
        });

        Schema::create('user_profiles', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->string('avatar_object_key')->nullable();
            $table->string('locale', 10)->default('id');
            $table->string('timezone', 40)->default('Asia/Makassar');
            $table->timestampsTz();
        });

        Schema::create('user_devices', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('app_target', 20);
            $table->string('platform', 16);
            $table->string('fcm_token')->unique();
            $table->string('device_label')->nullable();
            $table->timestampTz('last_seen_at')->nullable();
            $table->timestampsTz();
            $table->index(['user_id', 'app_target']);
        });

        Schema::create('otp_verifications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('purpose', 32);
            $table->string('channel', 24);
            $table->string('destination', 120)->index();
            $table->string('code_hash');
            $table->unsignedTinyInteger('attempts')->default(0);
            $table->unsignedTinyInteger('max_attempts')->default(5);
            $table->timestampTz('expires_at')->index();
            $table->timestampTz('verified_at')->nullable();
            $table->timestampsTz();
        });

        Schema::create('homes', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('name');
            $table->string('region_code', 16)->default('ID-SN-MKS')->index();
            $table->string('timezone', 40)->default('Asia/Makassar');
            $table->foreignId('created_by')->constrained('users');
            $table->timestampsTz();
            $table->softDeletesTz();
        });

        Schema::create('home_members', function (Blueprint $table) {
            $table->id();
            $table->foreignId('home_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('role', 24);
            $table->jsonb('permissions')->default('{}');
            $table->timestampsTz();
            $table->unique(['home_id', 'user_id']);
            $table->index(['user_id', 'role']);
        });

        Schema::create('home_addresses', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('home_id')->constrained()->cascadeOnDelete();
            $table->string('label', 60);
            $table->text('street_address');
            $table->string('province', 80)->default('Sulawesi Selatan');
            $table->string('city', 80)->default('Makassar');
            $table->string('district', 80)->nullable();
            $table->string('subdistrict', 80)->nullable();
            $table->string('postal_code', 10)->nullable();
            $table->boolean('is_primary')->default(false);
            $table->timestampsTz();
        });

        DB::statement('ALTER TABLE home_addresses ADD COLUMN location geography(Point, 4326) NOT NULL');
        DB::statement('CREATE INDEX home_addresses_location_gist ON home_addresses USING GIST (location)');
    }

    public function down(): void
    {
        Schema::dropIfExists('home_addresses');
        Schema::dropIfExists('home_members');
        Schema::dropIfExists('homes');
        Schema::dropIfExists('otp_verifications');
        Schema::dropIfExists('user_devices');
        Schema::dropIfExists('user_profiles');
        Schema::dropIfExists('users');
    }
};