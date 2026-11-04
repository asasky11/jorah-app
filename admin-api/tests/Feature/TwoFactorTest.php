<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\Totp;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\RateLimiter;
use Tests\TestCase;

class TwoFactorTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        RateLimiter::clear('login');
    }

    public function test_totp_matches_rfc6238_reference_vector(): void
    {
        // RFC 6238 Appendix B: secret "12345678901234567890" at T=59 → 287082 (SHA-1, 8 digits → last 6 = 287082)
        $secret = Totp::base32Encode('12345678901234567890');
        $this->assertSame('287082', Totp::code($secret, intdiv(59, 30)));
        $this->assertTrue(Totp::verify($secret, '287082', 59));
        $this->assertFalse(Totp::verify($secret, '000000', 59));
    }

    public function test_member_can_enable_two_factor_and_receives_recovery_codes(): void
    {
        $owner = User::factory()->owner()->create();
        $this->actingAs($owner);

        $this->getJson('/api/auth/two-factor')->assertOk()->assertJsonPath('enabled', false);
        $setup = $this->postJson('/api/auth/two-factor/setup')->assertOk();
        $secret = $setup->json('secret');
        $this->assertStringContainsString('otpauth://totp/', $setup->json('otpauthUri'));

        $this->postJson('/api/auth/two-factor/confirm', ['code' => '000000'])->assertUnprocessable();
        $this->assertFalse($owner->fresh()->hasTwoFactorEnabled());

        $confirm = $this->postJson('/api/auth/two-factor/confirm', ['code' => Totp::code($secret, intdiv(time(), 30))])->assertOk();
        $this->assertCount(8, $confirm->json('recoveryCodes'));
        $this->assertTrue($owner->fresh()->hasTwoFactorEnabled());
        $this->assertDatabaseHas('audit_logs', ['actor_id' => $owner->id, 'action' => 'auth.2fa.enable']);
        $this->getJson('/api/auth/me')->assertOk()->assertJsonPath('member.twoFactorEnabled', true);
    }

    public function test_login_requires_second_step_when_enabled(): void
    {
        $secret = Totp::generateSecret();
        $owner = User::factory()->owner()->create([
            'email' => 'owner@jorah.test',
            'password' => 'password123',
            'two_factor_secret' => $secret,
            'two_factor_recovery_codes' => [password_hash('AAAAAA-BBBBBB', PASSWORD_BCRYPT, ['cost' => 4])],
            'two_factor_confirmed_at' => now(),
        ]);

        $this->postJson('/api/auth/login', ['email' => 'owner@jorah.test', 'password' => 'password123'])
            ->assertStatus(202)->assertJsonPath('twoFactor', true);
        $this->assertGuest('web');

        $this->postJson('/api/auth/two-factor/challenge', ['code' => '123456'])->assertUnprocessable();
        $this->assertGuest('web');

        $this->postJson('/api/auth/two-factor/challenge', ['code' => Totp::code($secret, intdiv(time(), 30))])
            ->assertOk()->assertJsonPath('member.uid', (string) $owner->id);
        $this->assertAuthenticatedAs($owner, 'web');
    }

    public function test_recovery_code_works_once(): void
    {
        $secret = Totp::generateSecret();
        User::factory()->owner()->create([
            'email' => 'owner@jorah.test',
            'password' => 'password123',
            'two_factor_secret' => $secret,
            'two_factor_recovery_codes' => [password_hash('AAAAAA-BBBBBB', PASSWORD_BCRYPT, ['cost' => 4])],
            'two_factor_confirmed_at' => now(),
        ]);

        $this->postJson('/api/auth/login', ['email' => 'owner@jorah.test', 'password' => 'password123'])->assertStatus(202);
        $this->postJson('/api/auth/two-factor/challenge', ['code' => 'aaaaaa-bbbbbb'])->assertOk();

        $this->postJson('/api/auth/logout')->assertOk();
        $this->postJson('/api/auth/login', ['email' => 'owner@jorah.test', 'password' => 'password123'])->assertStatus(202);
        $this->postJson('/api/auth/two-factor/challenge', ['code' => 'AAAAAA-BBBBBB'])->assertUnprocessable();
    }

    public function test_challenge_without_pending_login_is_rejected(): void
    {
        $this->postJson('/api/auth/two-factor/challenge', ['code' => '123456'])->assertStatus(401);
    }

    public function test_disable_requires_valid_code(): void
    {
        $secret = Totp::generateSecret();
        $owner = User::factory()->owner()->create([
            'two_factor_secret' => $secret,
            'two_factor_recovery_codes' => [],
            'two_factor_confirmed_at' => now(),
        ]);
        $this->actingAs($owner);

        $this->deleteJson('/api/auth/two-factor', ['code' => '000000'])->assertUnprocessable();
        $this->assertTrue($owner->fresh()->hasTwoFactorEnabled());
        $this->deleteJson('/api/auth/two-factor', ['code' => Totp::code($secret, intdiv(time(), 30))])->assertOk();
        $this->assertFalse($owner->fresh()->hasTwoFactorEnabled());
        $this->assertDatabaseHas('audit_logs', ['actor_id' => $owner->id, 'action' => 'auth.2fa.disable']);
    }
}
