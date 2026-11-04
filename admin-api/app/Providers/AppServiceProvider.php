<?php

namespace App\Providers;

use App\Models\AppUser;
use App\Models\User;
use App\Policies\AppUserPolicy;
use App\Policies\UserPolicy;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void {}

    public function boot(): void
    {
        Gate::policy(AppUser::class, AppUserPolicy::class);
        Gate::policy(User::class, UserPolicy::class);

        Gate::define('view-audit', fn (User $u) => $u->isActive() && $u->isStaff());
        Gate::define('edit-settings', fn (User $u) => $u->isActive() && $u->isOwner());

        // تسجيل الدخول: 5 محاولات في الدقيقة لكل بريد+IP
        RateLimiter::for('login', fn (Request $r) => Limit::perMinute(5)->by(mb_strtolower((string) $r->input('email')).'|'.$r->ip()));
        // الدعوات: 10 في الدقيقة لكل عضو
        RateLimiter::for('invites', fn (Request $r) => Limit::perMinute(10)->by($r->user()?->id ?: $r->ip()));
        RateLimiter::for('api', fn (Request $r) => Limit::perMinute(120)->by($r->user()?->id ?: $r->ip()));
    }
}
