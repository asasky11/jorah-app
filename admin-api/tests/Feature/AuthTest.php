<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\RateLimiter;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        RateLimiter::clear('login');
    }

    public function test_owner_can_login_with_email_and_password(): void
    {
        $owner = User::factory()->owner()->create(['email' => 'owner@jorah.test', 'password' => 'password123']);

        $res = $this->postJson('/api/auth/login', ['email' => 'owner@jorah.test', 'password' => 'password123']);

        $res->assertOk()->assertJsonPath('member.role', 'owner')->assertJsonPath('member.uid', (string) $owner->id);
        $this->assertAuthenticatedAs($owner, 'web');
        $this->assertDatabaseHas('audit_logs', ['actor_id' => $owner->id, 'action' => 'auth.login']);
    }

    public function test_wrong_password_is_rejected_with_generic_message(): void
    {
        User::factory()->create(['email' => 'a@jorah.test', 'password' => 'password123']);

        $this->postJson('/api/auth/login', ['email' => 'a@jorah.test', 'password' => 'wrong-password'])
            ->assertUnprocessable()->assertJsonValidationErrors(['email']);
        $this->postJson('/api/auth/login', ['email' => 'nobody@jorah.test', 'password' => 'wrong-password'])
            ->assertUnprocessable()->assertJsonValidationErrors(['email']);
        $this->assertGuest('web');
    }

    public function test_revoked_member_cannot_login(): void
    {
        User::factory()->staff()->revoked()->create(['email' => 'old@jorah.test', 'password' => 'password123']);

        $this->postJson('/api/auth/login', ['email' => 'old@jorah.test', 'password' => 'password123'])->assertForbidden();
        $this->assertGuest('web');
    }

    public function test_login_is_rate_limited(): void
    {
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/auth/login', ['email' => 'x@jorah.test', 'password' => 'wrong-password']);
        }
        $this->postJson('/api/auth/login', ['email' => 'x@jorah.test', 'password' => 'wrong-password'])->assertStatus(429);
    }

    public function test_login_validates_input(): void
    {
        $this->postJson('/api/auth/login', ['email' => 'not-an-email', 'password' => 'short'])
            ->assertUnprocessable()->assertJsonValidationErrors(['email', 'password']);
    }

    public function test_guest_cannot_access_protected_routes(): void
    {
        $this->getJson('/api/stats')->assertUnauthorized();
        $this->getJson('/api/users')->assertUnauthorized();
        $this->getJson('/api/team')->assertUnauthorized();
    }

    public function test_revoked_member_with_live_session_is_blocked(): void
    {
        $u = User::factory()->staff()->create();
        $this->actingAs($u)->getJson('/api/stats')->assertOk();
        $u->forceFill(['status' => 'revoked'])->save();
        $this->actingAs($u)->getJson('/api/stats')->assertForbidden();
    }

    public function test_logout_ends_session(): void
    {
        $u = User::factory()->owner()->create();
        $this->actingAs($u)->postJson('/api/auth/logout')->assertOk();
        $this->assertGuest('web');
    }

    public function test_security_headers_are_present(): void
    {
        $res = $this->getJson('/api/stats');
        $res->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('Content-Security-Policy');
    }

    public function test_firebase_login_rejects_malformed_token(): void
    {
        $this->postJson('/api/auth/firebase', ['idToken' => 'garbage'])->assertUnprocessable();
    }
}
