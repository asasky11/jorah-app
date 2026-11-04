<?php

namespace App\Policies;

use App\Models\AppUser;
use App\Models\User;

class AppUserPolicy
{
    public function viewAny(User $u): bool
    {
        return $u->isActive();
    }

    public function view(User $u, AppUser $t): bool
    {
        return $u->isActive();
    }

    /** البيانات الطبية الحساسة: المالك فقط. */
    public function viewMedical(User $u, AppUser $t): bool
    {
        return $u->isActive() && $u->isOwner();
    }

    public function moderate(User $u, AppUser $t): bool
    {
        return $u->isActive() && $u->isStaff();
    }

    public function delete(User $u, AppUser $t): bool
    {
        return $u->isActive() && $u->isStaff();
    }
}
