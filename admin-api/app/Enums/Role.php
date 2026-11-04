<?php

namespace App\Enums;

enum Role: string
{
    case Owner = 'owner';
    case Staff = 'staff';
    case Collaborator = 'collaborator';

    public function label(): string
    {
        return match ($this) {
            self::Owner => 'المالك',
            self::Staff => 'موظف',
            self::Collaborator => 'متعاون',
        };
    }

    /** الأدوار التي يمكن منحها بالدعوة (المالك لا يُمنح بدعوة). */
    public static function invitable(): array
    {
        return [self::Staff->value, self::Collaborator->value];
    }
}
