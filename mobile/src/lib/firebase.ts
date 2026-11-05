import AsyncStorage from '@react-native-async-storage/async-storage';
import { getApp, getApps, initializeApp, type FirebaseApp } from 'firebase/app';
import * as FirebaseAuth from 'firebase/auth';
import { getFirestore, initializeFirestore, type Firestore } from 'firebase/firestore';
import { Platform } from 'react-native';

/**
 * Firebase نفسه الذي يستخدمه تطبيق iOS. الإعدادات من متغيرات `EXPO_PUBLIC_FIREBASE_*` في `.env.local`
 * (إعدادات «تطبيق ويب» من Firebase Console). بدونها يعمل التطبيق محلياً فقط.
 */
/**
 * مفتاح الويب (`EXPO_PUBLIC_FIREBASE_API_KEY`) مقيّد في Google Cloud بمواقع HTTP محددة، وتطبيق أندرويد لا يرسل
 * referer فتُرفض كل طلبات Auth وFirestore بـ «Requests from referer <empty> are blocked». لذلك يستخدم البناء الأصلي
 * مفتاحاً منفصلاً بلا قيود تطبيق (`EXPO_PUBLIC_FIREBASE_NATIVE_API_KEY`) إن وُجد، وإلا يعود إلى مفتاح الويب.
 */
const apiKey = (Platform.OS !== 'web' && process.env.EXPO_PUBLIC_FIREBASE_NATIVE_API_KEY) || process.env.EXPO_PUBLIC_FIREBASE_API_KEY;

const config = {
  apiKey,
  authDomain: process.env.EXPO_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.EXPO_PUBLIC_FIREBASE_PROJECT_ID,
  appId: process.env.EXPO_PUBLIC_FIREBASE_APP_ID,
};

export const isFirebaseConfigured = Boolean(config.apiKey && config.projectId && config.appId);

let app: FirebaseApp | undefined;
let auth: FirebaseAuth.Auth | undefined;
let db: Firestore | undefined;

if (isFirebaseConfigured) {
  app = getApps().length ? getApp() : initializeApp(config);
  if (Platform.OS === 'web') {
    auth = FirebaseAuth.getAuth(app);
  } else {
    // نسخة React Native من firebase/auth تصدّر getReactNativePersistence لكن أنواع TypeScript العامة لا تذكره.
    const getReactNativePersistence = (FirebaseAuth as unknown as {
      getReactNativePersistence: (storage: typeof AsyncStorage) => FirebaseAuth.Persistence;
    }).getReactNativePersistence;
    try {
      auth = FirebaseAuth.initializeAuth(app, { persistence: getReactNativePersistence(AsyncStorage) });
    } catch {
      // سبق التهيئة (إعادة تحميل سريعة أثناء التطوير).
      auth = FirebaseAuth.getAuth(app);
    }
  }
  if (Platform.OS === 'web') {
    db = getFirestore(app);
  } else {
    // على React Native يفشل اتصال WebChannel المتدفق على كثير من شبكات أندرويد («Could not reach Cloud
    // Firestore backend»)، فنترك المكتبة تكتشف الحاجة إلى الاستطلاع الطويل تلقائياً.
    try {
      db = initializeFirestore(app, { experimentalAutoDetectLongPolling: true });
    } catch {
      // سبق التهيئة (إعادة تحميل سريعة أثناء التطوير).
      db = getFirestore(app);
    }
  }
}

export { auth, db };

/** رسائل عربية لأشهر أخطاء Firebase Auth (كما في تطبيق iOS). */
export function arabicAuthError(error: unknown): string {
  const code = (error as { code?: string })?.code ?? '';
  switch (code) {
    case 'auth/wrong-password':
    case 'auth/invalid-credential':
    case 'auth/invalid-login-credentials':
      return 'البريد أو كلمة المرور غير صحيحة.';
    case 'auth/user-not-found':
      return 'لا يوجد حساب بهذا البريد. أنشئ حساباً جديداً.';
    case 'auth/email-already-in-use':
      return 'هذا البريد مسجّل مسبقاً. سجّل الدخول بدلاً من ذلك.';
    case 'auth/weak-password':
      return 'كلمة المرور ضعيفة؛ استخدم ٦ أحرف على الأقل.';
    case 'auth/invalid-email':
      return 'يرجى إدخال بريد إلكتروني صحيح.';
    case 'auth/network-request-failed':
      return 'تعذر الاتصال بالإنترنت. حاول مرة أخرى.';
    case 'auth/too-many-requests':
      return 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.';
    default:
      // مفتاح Firebase مقيّد بمواقع ويب فقط؛ على أندرويد لا يوجد referer فتُرفض الطلبات كلها.
      if (code.startsWith('auth/requests-from-referer')) {
        return 'إعداد مفتاح Firebase لا يسمح بالطلبات من تطبيق أندرويد. حدّث التطبيق إلى أحدث نسخة أو تواصل مع الدعم.';
      }
      return 'تعذر تسجيل الدخول. حاول مرة أخرى.';
  }
}
