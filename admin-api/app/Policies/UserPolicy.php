<?php

namespace App\Policies;

use App\Models\User;

/** إدارة فريق اللوحة: المالك فقط، ولا يعدّل نفسه. */
class UserPolicy
{
    public function viewAny(User $u): bool
    {
        return $u->isActive() && $u->isOwner();
    }

    public function invite(User $u): bool
    {
        return $u->isActive() && $u->isOwner();
    }

    public function update(User $u, User $t): bool
    {
        return $u->isActive() && $u->isOwner() && $u->id !== $t->id;
    }

    public function revoke(User $u, User $t): bool
    {
        return $u->isActive() && $u->isOwner() && $u->id !== $t->id;
    }
}
