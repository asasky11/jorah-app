import { GoogleAuthProvider, signInWithCredential, signInWithPopup, type Auth, type UserCredential } from 'firebase/auth';
import { Platform } from 'react-native';

/**
 * تسجيل الدخول عبر Google (نظير AuthModel.signInWithGoogle في iOS): الحساب نفسه يعمل على المنصتين.
 *
 * على الويب نستخدم نافذة Firebase القياسية، وعلى أندرويد تُستخدم مكتبة @react-native-google-signin الأصلية (تحتاج بناءً تطويرياً، لا Expo Go)
 * مع معرّف عميل الويب من Firebase للحصول على idToken يُقبل في Firebase Auth.
 * المكتبة تُحمَّل كسولاً حتى لا ينهار الويب أو Expo Go عند غيابها.
 */

/** معرّف عميل الويب (OAuth client_type 3 في google-services.json) الذي يصدر idToken لـ Firebase. */
export const GOOGLE_WEB_CLIENT_ID = process.env.EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID ?? '';

type GoogleSigninModule = typeof import('@react-native-google-signin/google-signin');

let cached: GoogleSigninModule | null | undefined;
let configured = false;

function loadModule(): GoogleSigninModule | null {
  if (Platform.OS === 'web') return null;
  if (cached !== undefined) return cached;
  try {
    // eslint-disable-next-line @typescript-eslint/no-require-imports
    cached = require('@react-native-google-signin/google-signin') as GoogleSigninModule;
  } catch {
    cached = null;
  }
  return cached;
}

/** هل تسجيل Google متاح في هذا البناء؟ (الوحدة الأصلية موجودة) */
export function isGoogleSignInAvailable(): boolean {
  if (Platform.OS === 'web') return true;
  const mod = loadModule();
  if (!mod) return false;
  try {
    // في Expo Go تغيب الوحدة الأصلية فيرمي الوصول إليها.
    return typeof mod.GoogleSignin?.signIn === 'function';
  } catch {
    return false;
  }
}

export type GoogleSignInResult = { status: 'success'; credential: UserCredential } | { status: 'cancelled' } | { status: 'error'; message: string };

/** يفتح حوار اختيار حساب Google ثم يسجّل الدخول في Firebase بالـ idToken. */
export async function signInWithGoogle(auth: Auth): Promise<GoogleSignInResult> {
  if (Platform.OS === 'web') {
    try {
      const credential = await signInWithPopup(auth, new GoogleAuthProvider());
      return { status: 'success', credential };
    } catch (error) {
      const code = (error as { code?: string })?.code ?? '';
      if (code === 'auth/popup-closed-by-user' || code === 'auth/cancelled-popup-request') return { status: 'cancelled' };
      if (code === 'auth/popup-blocked') return { status: 'error', message: 'حظر المتصفح نافذة تسجيل Google. اسمح بالنوافذ المنبثقة ثم حاول مجدداً.' };
      if (code === 'auth/unauthorized-domain') return { status: 'error', message: 'هذا النطاق غير مسموح به في إعدادات Firebase. أضفه ضمن Authorized domains ثم حاول مجدداً.' };
      // مفتاح واجهة Firebase مقيّد بمواقع محددة في Google Cloud ولا يشمل نطاق الموقع أو نطاق معالج تسجيل الدخول.
      if (code.startsWith('auth/requests-from-referer')) return { status: 'error', message: 'مفتاح Firebase مقيّد بمواقع لا تشمل هذا الموقع. من Google Cloud ← Credentials أضف نطاق الموقع ونطاق jorah-app.firebaseapp.com إلى قيود المفتاح.' };
      const message = (error as { message?: string })?.message;
      return { status: 'error', message: message ? `تعذر تسجيل الدخول عبر Google: ${message}` : 'تعذر تسجيل الدخول عبر Google.' };
    }
  }
  const mod = loadModule();
  if (!mod) return { status: 'error', message: 'تسجيل الدخول عبر Google غير متاح في هذا الإصدار.' };
  const { GoogleSignin, statusCodes } = mod;
  try {
    if (!configured) {
      GoogleSignin.configure({ webClientId: GOOGLE_WEB_CLIENT_ID });
      configured = true;
    }
    if (Platform.OS === 'android') await GoogleSignin.hasPlayServices({ showPlayServicesUpdateDialog: true });
    const response = await GoogleSignin.signIn();
    if (response.type !== 'success') return { status: 'cancelled' };
    const idToken = response.data.idToken;
    if (!idToken) return { status: 'error', message: 'لم يصل رمز التحقق من Google. حاول مرة أخرى.' };
    const credential = await signInWithCredential(auth, GoogleAuthProvider.credential(idToken));
    return { status: 'success', credential };
  } catch (error) {
    const code = (error as { code?: string })?.code ?? '';
    if (code === statusCodes.SIGN_IN_CANCELLED) return { status: 'cancelled' };
    if (code === statusCodes.IN_PROGRESS) return { status: 'error', message: 'تسجيل الدخول جارٍ بالفعل.' };
    if (code === statusCodes.PLAY_SERVICES_NOT_AVAILABLE) return { status: 'error', message: 'خدمات Google Play غير متوفرة أو تحتاج تحديثاً على هذا الجهاز.' };
    // DEVELOPER_ERROR (الرمز 10): بصمة مفتاح توقيع هذا البناء غير مسجّلة في Firebase لتطبيق أندرويد، أو معرّف عميل الويب خاطئ.
    if (code === 'DEVELOPER_ERROR' || code === '10' || String((error as { message?: string })?.message ?? '').includes('DEVELOPER_ERROR')) {
      return {
        status: 'error',
        message: 'هذه النسخة من التطبيق غير مسجّلة لتسجيل Google بعد. ثبّت أحدث نسخة من جرعة، أو سجّل بالبريد وكلمة المرور الآن.',
      };
    }
    const message = (error as { message?: string })?.message;
    return { status: 'error', message: message ? `تعذر تسجيل الدخول عبر Google: ${message}` : 'تعذر تسجيل الدخول عبر Google.' };
  }
}

/** يخرج من جلسة Google المحلية حتى يظهر حوار اختيار الحساب في المرة التالية. */
export async function signOutOfGoogle(): Promise<void> {
  const mod = loadModule();
  if (!mod) return;
  try {
    await mod.GoogleSignin.signOut();
  } catch {
    // لا شيء؛ الخروج من Firebase هو المهم.
  }
}
