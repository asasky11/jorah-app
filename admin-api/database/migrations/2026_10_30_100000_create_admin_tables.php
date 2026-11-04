<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // مستخدمو تطبيق جرعة (مرضى وشركاء رعاية)
        Schema::create('app_users', function (Blueprint $table) {
            $table->id();
            $table->string('uid', 128)->unique();            // Firebase uid
            $table->string('display_name', 80);
            $table->text('email')->nullable();                // مشفّر
            $table->string('email_hash', 64)->nullable()->index(); // للبحث دون فك التشفير
            $table->string('kind', 20)->default('patient')->index(); // patient | caregiver | both
            $table->string('status', 20)->default('active')->index(); // active | disabled
            $table->string('platform', 10)->default('ios');
            $table->boolean('alzheimer_mode')->default(false);
            $table->unsignedSmallInteger('medication_count')->default(0);
            $table->unsignedSmallInteger('caregiver_count')->default(0);
            $table->unsignedTinyInteger('adherence')->default(0);
            $table->longText('medical')->nullable();          // JSON مشفّر — للمالك فقط
            $table->timestamp('last_active_at')->nullable()->index();
            $table->timestamp('registered_at')->nullable();
            $table->timestamps();
            $table->softDeletes();
        });

        Schema::create('invites', function (Blueprint $table) {
            $table->id();
            $table->string('email')->unique();
            $table->string('role', 20);
            $table->string('token_hash', 64)->unique();
            $table->foreignId('invited_by')->constrained('users')->cascadeOnDelete();
            $table->timestamp('expires_at')->index();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamps();
        });

        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('actor_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('actor_name', 80);
            $table->string('actor_role', 20);
            $table->string('action', 40)->index();
            $table->string('target_type', 40)->nullable();
            $table->string('target_id', 128)->nullable();
            $table->string('details', 500)->nullable();
            $table->string('ip', 45)->nullable();
            $table->timestamp('created_at')->index();
        });

        Schema::create('settings', function (Blueprint $table) {
            $table->string('key', 60)->primary();
            $table->text('value')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('settings');
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('invites');
        Schema::dropIfExists('app_users');
    }
};
