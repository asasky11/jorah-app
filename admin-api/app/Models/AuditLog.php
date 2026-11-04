<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/** سجل تدقيق — إلحاق فقط. */
class AuditLog extends Model
{
    public $timestamps = false;

    protected $fillable = ['actor_id', 'actor_name', 'actor_role', 'action', 'target_type', 'target_id', 'details', 'ip', 'created_at'];

    protected function casts(): array
    {
        return ['created_at' => 'datetime'];
    }

    // لا تعديل ولا حذف على سجل التدقيق
    protected static function booted(): void
    {
        static::updating(fn () => false);
        static::deleting(fn () => false);
    }
}
