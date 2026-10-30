<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Models\User;

class Audit
{
    public static function log(User $actor, string $action, ?string $targetType = null, ?string $targetId = null, ?string $details = null): AuditLog
    {
        return AuditLog::create([
            'actor_id' => $actor->id,
            'actor_name' => $actor->name,
            'actor_role' => $actor->role->value,
            'action' => $action,
            'target_type' => $targetType,
            'target_id' => $targetId,
            'details' => $details !== null ? mb_substr($details, 0, 500) : null,
            'ip' => request()?->ip(),
            'created_at' => now(),
        ]);
    }
}
