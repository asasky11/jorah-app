<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** يرفض أي عضو مُلغى وصوله حتى لو كانت جلسته صالحة. */
class EnsureActiveMember
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (! $user || ! $user->isActive()) {
            if ($user) {
                auth()->guard('web')->logout();
                if ($request->hasSession()) {
                    $request->session()->invalidate();
                }
            }

            return response()->json(['message' => 'غير مصرح لك بالوصول إلى اللوحة.'], 403);
        }
        $user->forceFill(['last_seen_at' => now()])->saveQuietly();

        return $next($request);
    }
}
