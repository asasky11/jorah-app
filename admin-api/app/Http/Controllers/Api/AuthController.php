<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\FirebaseLoginRequest;
use App\Http\Requests\LoginRequest;
use App\Http\Resources\MemberResource;
use App\Models\Invite;
use App\Models\User;
use App\Services\Audit;
use App\Services\FirebaseTokenVerifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /** بريد + كلمة مرور (جلسة Sanctum SPA). */
    public function login(LoginRequest $request): JsonResponse
    {
        $credentials = $request->validated();
        $user = User::where('email', mb_strtolower($credentials['email']))->first();

        // مقارنة ثابتة الزمن حتى لو لم يوجد المستخدم (يمنع تعداد الحسابات)
        $ok = $user && $user->password && Auth::guard('web')->validate(['email' => $user->email, 'password' => $credentials['password']]);
        if (! $ok) {
            throw ValidationException::withMessages(['email' => 'البريد أو كلمة المرور غير صحيحة.']);
        }
        if (! $user->isActive()) {
            return response()->json(['message' => 'تم إلغاء وصولك إلى اللوحة.'], 403);
        }
        if ($user->hasTwoFactorEnabled()) {
            return TwoFactorController::beginChallenge($request, $user);
        }
        Auth::guard('web')->login($user);
        $request->session()->regenerate();
        Audit::log($user, 'auth.login');

        return response()->json(['member' => new MemberResource($user)]);
    }

    /** تسجيل دخول عبر Google من خلال Firebase ID token (يتحقق محلياً من التوقيع). */
    public function firebase(FirebaseLoginRequest $request, FirebaseTokenVerifier $verifier): JsonResponse
    {
        $claims = $verifier->verify($request->validated('idToken'));
        if (! $claims || empty($claims['email']) || empty($claims['email_verified'])) {
            return response()->json(['message' => 'رمز Google غير صالح أو البريد غير موثّق.'], 401);
        }
        $email = mb_strtolower($claims['email']);

        $user = DB::transaction(function () use ($email, $claims) {
            $user = User::where('email', $email)->first();
            if ($user) {
                if (! $user->firebase_uid) {
                    $user->forceFill(['firebase_uid' => $claims['sub']])->save();
                }

                return $user;
            }
            $invite = Invite::where('email', $email)->lockForUpdate()->first();
            if (! $invite || ! $invite->isUsable()) {
                return null;
            }
            $user = User::create([
                'name' => mb_substr($claims['name'] ?? $email, 0, 80),
                'email' => $email,
                'password' => null,
                'role' => $invite->role,
                'status' => 'active',
                'firebase_uid' => $claims['sub'],
                'invited_by' => $invite->invited_by,
                'email_verified_at' => now(),
            ]);
            $invite->forceFill(['accepted_at' => now()])->save();
            Audit::log($user, 'auth.login', 'invite', $email, 'قبول دعوة');

            return $user;
        });

        if (! $user) {
            return response()->json(['message' => 'هذا الحساب غير مصرح له. اطلب من المالك دعوتك.'], 403);
        }
        if (! $user->isActive()) {
            return response()->json(['message' => 'تم إلغاء وصولك إلى اللوحة.'], 403);
        }
        if ($user->hasTwoFactorEnabled()) {
            return TwoFactorController::beginChallenge($request, $user);
        }
        Auth::guard('web')->login($user);
        $request->session()->regenerate();
        Audit::log($user, 'auth.login', null, null, 'Google');

        return response()->json(['member' => new MemberResource($user)]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user->isActive()) {
            return response()->json(['message' => 'غير مصرح'], 403);
        }

        return response()->json(['member' => new MemberResource($user)]);
    }

    public function logout(Request $request): JsonResponse
    {
        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return response()->json(['ok' => true]);
    }
}
