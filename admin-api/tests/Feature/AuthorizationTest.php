<?php

namespace Tests\Feature;

use App\Models\AppUser;
use App\Models\AuditLog;
use App\Models\Invite;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthorizationTest extends TestCase
{
    use RefreshDatabase;

    private User $owner;

    private User $staff;

    private User $collab;

    private AppUser $patient;

    protected function setUp(): void
    {
        parent::setUp();
        $this->owner = User::factory()->owner()->create();
        $this->staff = User::factory()->staff()->create();
        $this->collab = User::factory()->collaborator()->create();
        $this->patient = AppUser::factory()->create(['status' => 'active', 'medical' => ['medications' => [['name' => 'ميتفورمين']], 'conditions' => []]]);
    }

    // ---------- قراءة ----------
    public function test_all_roles_can_read_stats_and_users(): void
    {
        foreach ([$this->owner, $this->staff, $this->collab] as $u) {
            $this->actingAs($u)->getJson('/api/stats')->assertOk()->assertJsonStructure(['totalUsers', 'activeUsers', 'weeklyActive']);
            $this->actingAs($u)->getJson('/api/users')->assertOk()->assertJsonPath('data.0.uid', $this->patient->uid);
        }
    }

    public function test_collaborator_sees_masked_email_but_staff_sees_full(): void
    {
        $this->actingAs($this->collab)->getJson('/api/users/'.$this->patient->uid)
            ->assertOk()->assertJsonPath('data.email', fn ($e) => str_contains($e, '•••'));
        $this->actingAs($this->staff)->getJson('/api/users/'.$this->patient->uid)
            ->assertOk()->assertJsonPath('data.email', $this->patient->email);
    }

    // ---------- البيانات الطبية: المالك فقط ----------
    public function test_only_owner_can_view_medical_data_and_it_is_audited(): void
    {
        $url = '/api/users/'.$this->patient->uid.'/medical';
        $this->actingAs($this->staff)->getJson($url)->assertForbidden();
        $this->actingAs($this->collab)->getJson($url)->assertForbidden();
        $this->actingAs($this->owner)->getJson($url)->assertOk()->assertJsonPath('medical.medications.0.name', 'ميتفورمين');
        $this->assertDatabaseHas('audit_logs', ['actor_id' => $this->owner->id, 'action' => 'user.view', 'target_id' => $this->patient->uid]);
    }

    public function test_medical_data_is_never_in_list_or_show_payload(): void
    {
        $this->actingAs($this->owner)->getJson('/api/users')->assertOk()->assertJsonMissingPath('data.0.medical');
        $this->actingAs($this->owner)->getJson('/api/users/'.$this->patient->uid)->assertOk()->assertJsonMissingPath('data.medical');
    }

    public function test_sensitive_fields_are_encrypted_at_rest(): void
    {
        $raw = \DB::table('app_users')->where('id', $this->patient->id)->first();
        $this->assertStringNotContainsString('ميتفورمين', (string) $raw->medical);
        $this->assertStringNotContainsString('@', (string) $raw->email);
    }

    // ---------- تعطيل / حذف ----------
    public function test_staff_can_disable_and_enable_but_collaborator_cannot(): void
    {
        $url = '/api/users/'.$this->patient->uid.'/status';
        $this->actingAs($this->collab)->patchJson($url, ['status' => 'disabled'])->assertForbidden();
        $this->actingAs($this->staff)->patchJson($url, ['status' => 'disabled'])->assertOk()->assertJsonPath('data.status', 'disabled');
        $this->actingAs($this->staff)->patchJson($url, ['status' => 'active'])->assertOk()->assertJsonPath('data.status', 'active');
        $this->actingAs($this->staff)->patchJson($url, ['status' => 'nuked'])->assertUnprocessable();
        $this->assertDatabaseHas('audit_logs', ['action' => 'user.disable', 'actor_id' => $this->staff->id]);
    }

    public function test_delete_requires_confirmation_and_wipes_sensitive_data(): void
    {
        $url = '/api/users/'.$this->patient->uid;
        $this->actingAs($this->collab)->deleteJson($url, ['confirm' => 'DELETE'])->assertForbidden();
        $this->actingAs($this->staff)->deleteJson($url)->assertUnprocessable();
        $this->actingAs($this->staff)->deleteJson($url, ['confirm' => 'DELETE'])->assertOk();
        $this->assertSoftDeleted('app_users', ['id' => $this->patient->id]);
        $this->assertNull(AppUser::withTrashed()->find($this->patient->id)->medical);
        $this->actingAs($this->staff)->getJson($url)->assertNotFound();
    }

    public function test_there_is_no_bulk_delete_route(): void
    {
        $this->actingAs($this->owner)->deleteJson('/api/users', ['confirm' => 'DELETE'])->assertStatus(405);
    }

    // ---------- الفريق: المالك فقط ----------
    public function test_only_owner_can_manage_team(): void
    {
        $this->actingAs($this->staff)->getJson('/api/team')->assertForbidden();
        $this->actingAs($this->collab)->postJson('/api/team/invites', ['email' => 'x@example.com', 'role' => 'staff'])->assertForbidden();
        $this->actingAs($this->staff)->patchJson('/api/team/members/'.$this->collab->id.'/role', ['role' => 'staff'])->assertForbidden();
        $this->actingAs($this->owner)->getJson('/api/team')->assertOk()->assertJsonCount(3, 'members');
    }

    public function test_owner_can_invite_change_role_and_revoke(): void
    {
        $this->actingAs($this->owner)->postJson('/api/team/invites', ['email' => 'New.Member@Example.com', 'role' => 'collaborator'])->assertCreated();
        $this->assertDatabaseHas('invites', ['email' => 'new.member@example.com', 'role' => 'collaborator']);

        $this->actingAs($this->owner)->patchJson('/api/team/members/'.$this->collab->id.'/role', ['role' => 'staff'])->assertOk()->assertJsonPath('data.role', 'staff');
        $this->actingAs($this->owner)->deleteJson('/api/team/members/'.$this->staff->id)->assertOk();
        $this->assertSame('revoked', $this->staff->fresh()->status);
        $this->assertDatabaseHas('audit_logs', ['action' => 'team.revoke', 'target_id' => (string) $this->staff->id]);
    }

    public function test_owner_cannot_invite_an_owner_or_change_own_role_or_revoke_self(): void
    {
        $this->actingAs($this->owner)->postJson('/api/team/invites', ['email' => 'boss@example.com', 'role' => 'owner'])->assertUnprocessable();
        $this->actingAs($this->owner)->patchJson('/api/team/members/'.$this->owner->id.'/role', ['role' => 'staff'])->assertForbidden();
        $this->actingAs($this->owner)->deleteJson('/api/team/members/'.$this->owner->id)->assertForbidden();
        $this->assertSame('active', $this->owner->fresh()->status);
    }

    public function test_cannot_invite_existing_active_member(): void
    {
        $this->actingAs($this->owner)->postJson('/api/team/invites', ['email' => $this->staff->email, 'role' => 'staff'])
            ->assertUnprocessable()->assertJsonValidationErrors(['email']);
    }

    public function test_invites_are_rate_limited(): void
    {
        for ($i = 0; $i < 10; $i++) {
            $this->actingAs($this->owner)->postJson('/api/team/invites', ['email' => "m{$i}@example.com", 'role' => 'staff']);
        }
        $this->actingAs($this->owner)->postJson('/api/team/invites', ['email' => 'm99@example.com', 'role' => 'staff'])->assertStatus(429);
    }

    public function test_owner_can_cancel_invite(): void
    {
        $inv = Invite::create(['email' => 'p@example.com', 'role' => 'staff', 'token_hash' => hash('sha256', 'x'), 'invited_by' => $this->owner->id, 'expires_at' => now()->addDay()]);
        $this->actingAs($this->owner)->deleteJson('/api/team/invites/'.$inv->id)->assertOk();
        $this->assertDatabaseMissing('invites', ['id' => $inv->id]);
    }

    // ---------- السجل والإعدادات ----------
    public function test_audit_log_visible_to_staff_and_owner_only(): void
    {
        $this->actingAs($this->collab)->getJson('/api/activity')->assertForbidden();
        $this->actingAs($this->staff)->getJson('/api/activity')->assertOk();
        $this->actingAs($this->owner)->getJson('/api/activity')->assertOk();
    }

    public function test_audit_log_is_append_only(): void
    {
        $this->actingAs($this->staff)->patchJson('/api/users/'.$this->patient->uid.'/status', ['status' => 'disabled']);
        $log = AuditLog::first();
        $this->assertFalse($log->update(['details' => 'tampered']));
        $this->assertFalse($log->delete());
        $this->assertDatabaseCount('audit_logs', 1);
    }

    public function test_only_owner_can_update_settings_and_input_is_validated(): void
    {
        $payload = ['panelName' => 'لوحة', 'sessionTimeoutMinutes' => 30, 'requireDeleteConfirmation' => true, 'auditRetentionDays' => 90, 'maintenanceBanner' => ''];
        $this->actingAs($this->staff)->getJson('/api/settings')->assertOk()->assertJsonPath('sessionTimeoutMinutes', 60);
        $this->actingAs($this->staff)->putJson('/api/settings', $payload)->assertForbidden();
        $this->actingAs($this->owner)->putJson('/api/settings', $payload)->assertOk()->assertJsonPath('sessionTimeoutMinutes', 30);
        $this->actingAs($this->owner)->putJson('/api/settings', ['sessionTimeoutMinutes' => 1] + $payload)->assertUnprocessable();
    }
}
