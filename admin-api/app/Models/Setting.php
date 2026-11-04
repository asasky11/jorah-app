<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Setting extends Model
{
    protected $primaryKey = 'key';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = ['key', 'value'];

    public const DEFAULTS = [
        'panelName' => 'لوحة تحكم جرعة',
        'sessionTimeoutMinutes' => 60,
        'requireDeleteConfirmation' => true,
        'auditRetentionDays' => 90,
        'maintenanceBanner' => '',
    ];

    public static function all_(): array
    {
        $stored = static::query()->pluck('value', 'key')->map(fn ($v) => json_decode($v, true))->all();

        return array_merge(self::DEFAULTS, $stored);
    }

    public static function put(array $values): void
    {
        foreach ($values as $k => $v) {
            static::updateOrCreate(['key' => $k], ['value' => json_encode($v)]);
        }
    }
}
