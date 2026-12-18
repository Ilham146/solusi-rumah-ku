<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('booking_invoices', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('invoice_number', 40)->unique();
            $table->foreignId('booking_id')->unique()->constrained('bookings')->restrictOnDelete();
            $table->unsignedBigInteger('base_service_fee')->default(0);
            $table->unsignedBigInteger('visit_fee')->default(0);
            $table->bigInteger('adjustment_fee')->default(0);
            $table->unsignedBigInteger('total_amount')->default(0);
            $table->string('currency', 3)->default('IDR');
            $table->string('status', 24)->default('issued');
            $table->timestampTz('issued_at');
            $table->timestampTz('paid_at')->nullable();
            $table->timestampTz('voided_at')->nullable();
            $table->text('notes')->nullable();
            $table->timestampsTz();

            $table->index(['status', 'issued_at']);
        });

        Schema::create('booking_payments', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('booking_invoice_id')->constrained('booking_invoices')->restrictOnDelete();
            $table->foreignId('booking_id')->constrained('bookings')->restrictOnDelete();
            $table->foreignId('initiated_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('method', 24);
            $table->string('provider', 24);
            $table->string('external_order_id', 80)->unique();
            $table->string('provider_transaction_id', 100)->nullable();
            $table->string('payment_channel', 40)->nullable();
            $table->unsignedBigInteger('amount');
            $table->string('currency', 3)->default('IDR');
            $table->string('status', 24)->default('pending');
            $table->string('snap_token', 255)->nullable();
            $table->string('payment_url', 500)->nullable();
            $table->timestampTz('expires_at')->nullable();
            $table->timestampTz('paid_at')->nullable();
            $table->string('confirmed_by_type', 16)->nullable();
            $table->unsignedBigInteger('confirmed_by_id')->nullable();
            $table->jsonb('metadata')->default('{}');
            $table->timestampsTz();

            $table->index(['booking_id', 'status']);
            $table->index(['booking_invoice_id', 'status']);
            $table->index(['provider', 'status']);
        });

        Schema::create('booking_reviews', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('booking_id')->unique()->constrained('bookings')->restrictOnDelete();
            $table->foreignId('customer_id')->constrained('users')->restrictOnDelete();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->restrictOnDelete();
            $table->unsignedTinyInteger('rating');
            $table->text('comment')->nullable();
            $table->jsonb('tags')->default('[]');
            $table->boolean('is_visible')->default(true);
            $table->foreignId('moderated_by')->nullable()->constrained('admins')->nullOnDelete();
            $table->timestampTz('moderated_at')->nullable();
            $table->text('moderation_note')->nullable();
            $table->timestampsTz();

            $table->index(['technician_profile_id', 'is_visible', 'created_at'], 'booking_reviews_tech_vis_idx');
        });

        DB::statement("ALTER TABLE booking_invoices ADD CONSTRAINT chk_booking_invoice_status CHECK (status IN ('issued', 'paid', 'void'))");
        DB::statement('ALTER TABLE booking_invoices ADD CONSTRAINT chk_booking_invoice_amounts CHECK (base_service_fee >= 0 AND visit_fee >= 0 AND total_amount >= 0 AND (base_service_fee + visit_fee + adjustment_fee = total_amount))');
        DB::statement("ALTER TABLE booking_payments ADD CONSTRAINT chk_booking_payment_method CHECK (method IN ('cash', 'gateway'))");
        DB::statement("ALTER TABLE booking_payments ADD CONSTRAINT chk_booking_payment_status CHECK (status IN ('pending', 'paid', 'failed', 'expired', 'cancelled', 'refunded'))");
        DB::statement('ALTER TABLE booking_payments ADD CONSTRAINT chk_booking_payment_amount CHECK (amount > 0)');
        DB::statement('ALTER TABLE booking_reviews ADD CONSTRAINT chk_booking_review_rating CHECK (rating BETWEEN 1 AND 5)');
    }

    public function down(): void
    {
        Schema::dropIfExists('booking_reviews');
        Schema::dropIfExists('booking_payments');
        Schema::dropIfExists('booking_invoices');
    }
};