import AsyncStorage from '@react-native-async-storage/async-storage';
import { deleteUser, EmailAuthProvider, reauthenticateWithCredential, type User } from 'firebase/auth';
import { collection, doc, getDocs, writeBatch, type DocumentReference } from 'firebase/firestore';

import { auth, db } from './firebase';
import { signInWithGoogle } from './googleSignIn';

/**
 * حذف الحساب نهائياً (نظير AccountDeletionService.swift في iOS):
 * 1. مسح كل مستندات `users/{uid}` ومجموعاتها الفرعية من Firestore.
 * 2. فك الارتباط مع المريض الذي يتابعه هذا الحساب (مستندا followers/companions لديه).
 * 3. حذف المستخدم من Firebase Auth، مع إعادة المصادقة إن طلبها Firebase (auth/requires-recent-login).
 * 4. مسح البيانات المحلية (مفاتيح `jorah.*`) ثم تسجيل الخروج (يقوم به المتصل).
 */

/** المجموعات الفرعية تحت `users/{uid}` كما تعرّفها firestore.rules. */
export const USER_SUBCOLLECTIONS = ['data', 'location', 'locationAlerts', 'symptomAlerts', 'health', 'care', 'careFeed', 'followers', 'companions'] as const;

/** الكلمة التي يجب كتابتها حرفياً لتفعيل زر الحذف. */
export const DELETE_CONFIRMATION_WORD = 'حذف';

export type DeletionErrorKind = 'notSignedIn' | 'cloudUnavailable' | 'reauthCancelled' | 'missingPassword';

const deletionMessages: Record<DeletionErrorKind, string> = {
  notSignedIn: 'لا توجد جلسة سحابية لهذا الحساب. سجّل الدخول مجدداً ثم أعد المحاولة.',
  cloudUnavailable: 'حذف الحساب يحتاج اتصالاً بخدمة السحاب.',
  reauthCancelled: 'أُلغي التحقق من الهوية؛ لم يُحذف الحساب.',
  missingPassword: 'أدخل كلمة المرور لتأكيد هويتك.',
};

export class DeletionError extends Error {
  constructor(readonly kind: DeletionErrorKind) {
    super(deletionMessages[kind]);
    this.name = 'DeletionError';
  }
}

/** هل دخل المستخدم بالبريد وكلمة المرور (فتلزم كلمة المرور للتأكيد)؟ */
export function usesPasswordProvider(user: User | null | undefined): boolean {
  return Boolean(user?.providerData.some((p) => p.providerId === EmailAuthProvider.PROVIDER_ID));
}

/** رسالة عربية لأخطاء الحذف وإعادة المصادقة. */
export function deletionErrorMessage(error: unknown): string {
  if (error instanceof DeletionError) return error.message;
  const code = (error as { code?: string })?.code ?? '';
  switch (code) {
    case 'auth/wrong-password':
    case 'auth/invalid-credential':
    case 'auth/invalid-login-credentials':
      return 'كلمة المرور غير صحيحة.';
    case 'auth/network-request-failed':
      return 'لا يوجد اتصال بالإنترنت.';
    case 'auth/too-many-requests':
      return 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.';
    case 'auth/user-mismatch':
      return 'الحساب الذي أكّدت هويته يختلف عن الحساب الحالي.';
    default: {
      const message = (error as { message?: string })?.message;
      return message ? `تعذّر حذف الحساب: ${message}` : 'تعذّر حذف الحساب. حاول مرة أخرى.';
    }
  }
}

async function reauthenticate(user: User, password: string | null): Promise<void> {
  const providers = user.providerData.map((p) => p.providerId);
  if (providers.includes(EmailAuthProvider.PROVIDER_ID)) {
    if (!password) throw new DeletionError('missingPassword');
    if (!user.email) throw new DeletionError('notSignedIn');
    await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email, password));
    return;
  }
  if (providers.includes('google.com') && auth) {
    // إعادة الدخول بالحساب نفسه عبر Google تجدّد الجلسة بما يكفي لحذف المستخدم.
    const result = await signInWithGoogle(auth);
    if (result.status === 'cancelled') throw new DeletionError('reauthCancelled');
    if (result.status === 'error') throw new Error(result.message);
    if (result.credential.user.uid !== user.uid) throw Object.assign(new Error('user mismatch'), { code: 'auth/user-mismatch' });
    return;
  }
  throw new DeletionError('reauthCancelled');
}

async function wipeFirestoreData(uid: string, linkedPatientUID: string | null): Promise<void> {
  if (!db) throw new DeletionError('cloudUnavailable');
  const pending: DocumentReference[] = [];
  for (const name of USER_SUBCOLLECTIONS) {
    const snapshot = await getDocs(collection(db, 'users', uid, name));
    for (const document of snapshot.docs) pending.push(document.ref);
  }
  // الربط لدى الطرف الآخر: مستندا المتابعة والموقع المرافق في حساب المريض الذي يتابعه هذا الحساب.
  if (linkedPatientUID && linkedPatientUID !== uid) {
    pending.push(doc(db, 'users', linkedPatientUID, 'followers', uid));
    pending.push(doc(db, 'users', linkedPatientUID, 'companions', uid));
  }
  // دفعات Firestore محدودة بـ 500 عملية.
  for (let start = 0; start < pending.length; start += 400) {
    const batch = writeBatch(db);
    for (const ref of pending.slice(start, start + 400)) batch.delete(ref);
    await batch.commit();
  }
}

/** يقرأ معرّف المريض المرتبط بهذا الحساب من التخزين المحلي (patientLink.ts). */
async function linkedPatientUIDFor(uid: string): Promise<string | null> {
  try {
    const raw = await AsyncStorage.getItem(`jorah.linkedPatient.${uid}`);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as { uid?: unknown };
    return typeof parsed.uid === 'string' ? parsed.uid : null;
  } catch {
    return null;
  }
}

/** يمسح كل مفاتيح `jorah.*` من التخزين المحلي (اللقطات والمرفقات والروابط والتفضيلات). */
export async function wipeLocalData(): Promise<void> {
  try {
    const keys = await AsyncStorage.getAllKeys();
    const ours = keys.filter((key) => key.startsWith('jorah.'));
    if (ours.length) await AsyncStorage.multiRemove(ours);
  } catch {
    // لا شيء؛ الحساب السحابي حُذف فعلاً وهذا هو المهم.
  }
}

/**
 * يحذف بيانات المستخدم الحالي ثم حسابه. يرمي خطأً (DeletionError أو خطأ Firebase) عند الفشل قبل حذف الحساب.
 * بعد النجاح يكون المستخدم خارج الجلسة تلقائياً (onAuthStateChanged يصل بـ null).
 * @param password كلمة المرور لحسابات البريد؛ تُعاد المصادقة بها أولاً حتى لا تنقطع العملية بعد مسح البيانات.
 */
export async function deleteAccount(password: string | null): Promise<void> {
  if (!auth || !db) throw new DeletionError('cloudUnavailable');
  const user = auth.currentUser;
  if (!user) throw new DeletionError('notSignedIn');
  const uid = user.uid;

  if (usesPasswordProvider(user)) await reauthenticate(user, password);

  await wipeFirestoreData(uid, await linkedPatientUIDFor(uid));

  try {
    await deleteUser(user);
  } catch (error) {
    if ((error as { code?: string })?.code !== 'auth/requires-recent-login') throw error;
    await reauthenticate(user, password);
    await deleteUser(auth.currentUser ?? user);
  }

  await wipeLocalData();
}
