<?php

namespace Database\Seeders;

use App\Enums\Role;
use App\Models\AppUser;
use App\Models\AuditLog;
use App\Models\Invite;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/** بيانات تجريبية مجهولة للتطوير المحلي. كلمة المرور لكل الحسابات: password */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $owner = User::factory()->owner()->create(['name' => 'المطوّر (المالك)', 'email' => 'owner@jorah.test']);
        $staff = User::factory()->staff()->create(['name' => 'موظف الدعم', 'email' => 'staff@jorah.test', 'invited_by' => $owner->id]);
        User::factory()->collaborator()->create(['name' => 'متعاون خارجي', 'email' => 'collab@jorah.test', 'invited_by' => $owner->id]);
        User::factory()->staff()->revoked()->create(['name' => 'موظف سابق', 'email' => 'old-staff@jorah.test', 'invited_by' => $owner->id]);

        $users = AppUser::factory()->count(148)->create();

        Invite::create(['email' => 'new.member@jorah.test', 'role' => Role::Collaborator, 'token_hash' => hash('sha256', Str::random(40)), 'invited_by' => $owner->id, 'expires_at' => now()->addDays(5)]);

        $entries = [
            [$owner, 'auth.login', null, null, null, 2],
            [$staff, 'user.disable', 'app_user', $users[7]->uid, $users[7]->display_name, 27],
            [$owner, 'team.invite', 'invite', 'new.member@jorah.test', 'collaborator', 49],
            [$staff, 'user.enable', 'app_user', $users[12]->uid, $users[12]->display_name, 77],
            [$owner, 'team.revoke', 'user', '4', 'موظف سابق', 148],
            [$owner, 'settings.update', null, null, 'مهلة الجلسة: 60 دقيقة', 218],
        ];
        foreach ($entries as [$actor, $action, $tt, $tid, $details, $hoursAgo]) {
            AuditLog::create(['actor_id' => $actor->id, 'actor_name' => $actor->name, 'actor_role' => $actor->role->value, 'action' => $action, 'target_type' => $tt, 'target_id' => $tid, 'details' => $details, 'ip' => '127.0.0.1', 'created_at' => now()->subHours($hoursAgo)]);
        }
    }
}
