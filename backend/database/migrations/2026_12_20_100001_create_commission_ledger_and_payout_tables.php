<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('technician_payout_requests', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('payout_number', 40)->unique();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->restrictOnDelete();
            $table->foreignId('requested_by')->nullable()->constrained('users')->nullOnDelete();
            $table->unsignedBigInteger('amount');
            $table->string('currency', 3)->default('IDR');
            $table->string('bank_name', 60);
            $table->string('account_number', 40);
            $table->string('account_holder_name', 120);
            $table->string('status', 24)->default('pending');
            $table->text('notes')->nullable();
            $table->text('admin_notes')->nullable();
            $table->string('transfer_reference', 100)->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('admins')->nullOnDelete();
            $table->timestampTz('approved_at')->nullable();
            $table->timestampTz('paid_at')->nullable();
            $table->timestampTz('rejected_at')->nullable();
            $table->timestampTz('cancelled_at')->nullable();
            $table->timestampsTz();

            $table->index(['technician_profile_id', 'status', 'created_at'], 'tech_payouts_profile_status_idx');
            $table->index(['status', 'created_at'], 'tech_payouts_status_created_idx');
        });

        Schema::create('technician_ledger_entries', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('technician_profile_id')->constrained('technician_profiles')->restrictOnDelete();
            $table->foreignId('booking_id')->nullable()->constrained('bookings')->restrictOnDelete();
            $table->foreignId('booking_invoice_id')->nullable()->constrained('booking_invoices')->restrictOnDelete();
            $table->foreignId('booking_payment_id')->nullable()->constrained('booking_payments')->restrictOnDelete();
            $table->foreignId('payout_request_id')->nullable()->constrained('technician_payout_requests')->restrictOnDelete();
            $table->string('entry_type', 32);
            $table->string('direction', 8);
            $table->unsignedBigInteger('gross_amount')->default(0);
            $table->unsignedInteger('commission_rate_bps')->default(0);
            $table->unsignedBigInteger('commission_amount')->default(0);
            $table->bigInteger('delta_amount');
            $table->bigInteger('balance_after');
            $table->string('currency', 3)->default('IDR');
            $table->string('idempotency_key', 120)->unique();
            $table->string('description', 255);
            $table->jsonb('metadata')->default('{}');
            $table->string('created_by_type', 16)->nullable();
            $table->unsignedBigInteger('created_by_id')->nullable();
            $table->timestampTz('created_at')->useCurrent();

            $table->index(['technician_profile_id', 'id'], 'tech_ledger_profile_id_idx');
            $table->index(['entry_type', 'created_at'], 'tech_ledger_type_created_idx');
            $table->index('booking_payment_id', 'tech_ledger_payment_idx');
            $table->index('payout_request_id', 'tech_ledger_payout_idx');
        });

        DB::statement("ALTER TABLE technician_payout_requests ADD CONSTRAINT chk_payout_status CHECK (status IN ('pending', 'approved', 'paid', 'rejected', 'cancelled'))");
        DB::statement('ALTER TABLE technician_payout_requests ADD CONSTRAINT chk_payout_amount CHECK (amount > 0)');

        DB::statement("ALTER TABLE technician_ledger_entries ADD CONSTRAINT chk_ledger_entry_type CHECK (entry_type IN ('earning_credit', 'commission_debit', 'refund_reversal', 'payout_reserve', 'payout_refund', 'manual_adjustment'))");
        DB::statement("ALTER TABLE technician_ledger_entries ADD CONSTRAINT chk_ledger_direction CHECK (direction IN ('credit', 'debit'))");
        DB::statement('ALTER TABLE technician_ledger_entries ADD CONSTRAINT chk_ledger_commission_bps CHECK (commission_rate_bps BETWEEN 0 AND 10000)');
        DB::statement("ALTER TABLE technician_ledger_entries ADD CONSTRAINT chk_ledger_delta_direction CHECK ((direction = 'credit' AND delta_amount > 0) OR (direction = 'debit' AND delta_amount < 0))");
    }

    public function down(): void
    {
        Schema::dropIfExists('technician_ledger_entries');
        Schema::dropIfExists('technician_payout_requests');
    }
};