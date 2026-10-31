<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\TwoFactorCodeRequest;
use App\Http\Resources\MemberResource;
use App\Models\User;
use App\Services\Audit;
use App\Services\Totp;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;

/**
 * التحقق بخطوتين لأعضاء اللوحة: تفعيل عبر تطبيق مصادقة (TOTP)، تأكيد، تعطيل،
 * وإكمال تسجيل الدخول عندما يكون التحقق مفعّلاً. السر ورموز الاسترداد مشفّران.
 */
class TwoFactorController extends Controller
{
    public const PENDING_KEY = 'two_factor.pending_user_id';

    public const PENDING_TTL_MINUTES = 5;

    /** حالة التحقق للعضو الحالي. */
    public function status(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json([
            'enabled' => $user->hasTwoFactorEnabled(),
            'pendingSetup' => (bool) $user->two_factor_secret && ! $user->hasTwoFactorEnabled(),
            'recoveryCodesLeft' => $user->hasTwoFactorEnabled() ? count($user->two_factor_recovery_codes ?? []) : 0,
        ]);
    }

    /** يولّد سراً جديداً (غير مؤكد) ويعيد رابط QR؛ لا يُفعَّل حتى يُؤكَّد برمز صحيح. */
    public function setup(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->hasTwoFactorEnabled()) {
            return response()->json(['message' => 'التحقق بخطوتين مفعّل بالفعل. عطّله أولاً لإعادة الإعداد.'], 409);
        }
        $secret = Totp::generateSecret();
        $user->forceFill(['two_factor_secret' => $secret, 'two_factor_recovery_codes' => null, 'two_factor_confirmed_at' => null])->save();

        return response()->json([
            'secret' => $secret,
            'otpauthUri' => Totp::otpauthUri($secret, $user->email, config('app.name', 'Jorah')),
        ]);
    }

    /** يؤكد الإعداد برمز من التطبيق ويعيد رموز الاسترداد (تُعرض مرة واحدة). */
    public function confirm(TwoFactorCodeRequest $request): JsonResponse
    {
        $user = $request->user();
        if (! $user->two_factor_secret || $user->hasTwoFactorEnabled()) {
            return response()->json(['message' => 'ابدأ الإعداد أولاً.'], 409);
        }
        if (! Totp::verify($user->two_factor_secret, $request->validated('code'))) {
            throw ValidationException::withMessages(['code' => 'الرمز غير صحيح. تأكد من ساعة الهاتف وأعد المحاولة.']);
        }
        $codes = Totp::recoveryCodes();
        $user->forceFill([
            'two_factor_recovery_codes' => array_map(fn ($c) => password_hash($c, PASSWORD_BCRYPT, ['cost' => 4]), $codes),
            'two_factor_confirmed_at' => now(),
        ])->save();
        Audit::log($user, 'auth.2fa.enable');

        return response()->json(['recoveryCodes' => $codes]);
    }

    /** يعطّل التحقق بعد رمز صحيح (أو رمز استرداد). */
    public function disable(TwoFactorCodeRequest $request): JsonResponse
    {
        $user = $request->user();
        if (! $user->hasTwoFactorEnabled()) {
            // إعداد غير مكتمل: يُلغى بلا رمز.
            $user->forceFill(['two_factor_secret' => null, 'two_factor_recovery_codes' => null, 'two_factor_confirmed_at' => null])->save();

            return response()->json(['ok' => true]);
        }
        if (! $this->consumeCode($user, $request->validated('code'))) {
            throw ValidationException::withMessages(['code' => 'الرمز غير صحيح.']);
        }
        $user->forceFill(['two_factor_secret' => null, 'two_factor_recovery_codes' => null, 'two_factor_confirmed_at' => null])->save();
        Audit::log($user, 'auth.2fa.disable');

        return response()->json(['ok' => true]);
    }

    /** الخطوة الثانية من تسجيل الدخول: بعد نجاح كلمة المرور أو Google وُضع المستخدم في الجلسة بانتظار الرمز. */
    public function challenge(TwoFactorCodeRequest $request): JsonResponse
    {
        $pending = $request->session()->get(self::PENDING_KEY);
        $user = $pending && now()->lessThan($pending['expires_at']) ? User::find($pending['id']) : null;
        if (! $user || ! $user->isActive() || ! $user->hasTwoFactorEnabled()) {
            $request->session()->forget(self::PENDING_KEY);

            return response()->json(['message' => 'انتهت مهلة التحقق. سجّل الدخول من جديد.'], 401);
        }
        if (! $this->consumeCode($user, $request->validated('code'))) {
            throw ValidationException::withMessages(['code' => 'الرمز غير صحيح.']);
        }
        $request->session()->forget(self::PENDING_KEY);
        Auth::guard('web')->login($user);
        $request->session()->regenerate();
        Audit::log($user, 'auth.login', null, null, 'تحقق بخطوتين');

        return response()->json(['member' => new MemberResource($user)]);
    }

    /** يضع المستخدم في انتظار الخطوة الثانية بدل تسجيل دخوله. */
    public static function beginChallenge(Request $request, User $user): JsonResponse
    {
        $request->session()->put(self::PENDING_KEY, ['id' => $user->id, 'expires_at' => now()->addMinutes(self::PENDING_TTL_MINUTES)]);

        return response()->json(['twoFactor' => true], 202);
    }

    /** يقبل رمز TOTP أو رمز استرداد (يُستهلك عند الاستخدام). */
    private function consumeCode(User $user, string $code): bool
    {
        if (Totp::verify($user->two_factor_secret, $code)) {
            return true;
        }
        $codes = $user->two_factor_recovery_codes ?? [];
        foreach ($codes as $index => $hash) {
            if (password_verify(strtoupper($code), $hash)) {
                unset($codes[$index]);
                $user->forceFill(['two_factor_recovery_codes' => array_values($codes)])->save();

                return true;
            }
        }

        return false;
    }
}
