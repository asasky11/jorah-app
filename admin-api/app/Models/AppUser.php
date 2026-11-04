<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;

/** مستخدم تطبيق جرعة (مريض / شريك رعاية). */
class AppUser extends Model
{
    use HasFactory, SoftDeletes;

    protected $fillable = [
        'uid', 'display_name', 'email', 'kind', 'status', 'platform', 'alzheimer_mode',
        'medication_count', 'caregiver_count', 'adherence', 'medical', 'last_active_at', 'registered_at',
    ];

    protected $hidden = ['medical', 'email_hash', 'deleted_at'];

    protected function casts(): array
    {
        return [
            'email' => 'encrypted',
            'medical' => 'encrypted:array',
            'alzheimer_mode' => 'boolean',
            'last_active_at' => 'datetime',
            'registered_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::saving(function (AppUser $u) {
            $u->email_hash = $u->email ? hash('sha256', mb_strtolower(trim($u->email))) : null;
        });
    }
}
