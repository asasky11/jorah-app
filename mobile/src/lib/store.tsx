import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import {
  createUserWithEmailAndPassword,
  onAuthStateChanged,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signOut as firebaseSignOut,
  updateProfile,
} from 'firebase/auth';
import { doc, onSnapshot, serverTimestamp, setDoc } from 'firebase/firestore';
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { Platform } from 'react-native';

import { arabicAuthError, auth, db, isFirebaseConfigured } from './firebase';
import { isGoogleSignInAvailable, signInWithGoogle as googleSignIn, signOutOfGoogle } from './googleSignIn';
import {
  defaultSettings,
  emptySnapshot,
  isoDate,
  medicationOccurrences,
  newID,
  normalizeSnapshot,
  type AppSettings,
  type Attachment,
  type Caregiver,
  type MedicalProfile,
  type MedicationInfo,
  type ReminderItem,
  type RepeatRule,
  type SafeZone,
  type SkipReason,
  type Snapshot,
} from './model';
import { prepareNotifications, SNOOZE_ACTION, syncDoseNotifications, TAKEN_ACTION } from './notifications';

export interface Account {
  uid: string | null;
  email: string | null;
  displayName: string;
  isGuest: boolean;
}

export type SyncStatus =
  | { kind: 'local' }
  | { kind: 'syncing' }
  | { kind: 'synced'; at: Date }
  | { kind: 'failed'; message: string };

export interface NewMedication {
  name: string;
  dosage: string;
  shape: MedicationInfo['shape'];
  color: MedicationInfo['color'];
  instruction: MedicationInfo['instruction'];
  isCritical: boolean;
  times: number[];
  rule: RepeatRule;
}

export interface NewAppointment {
  title: string;
  detail: string;
  time: Date;
  location?: string;
  notes?: string;
  reminderLeadTime?: number;
  hospitalRecordID?: string;
}

/** نوع آخر إجراء على جرعة، لشريط التأكيد والتراجع (DoseAction.Kind في iOS). */
export type DoseActionKind = 'taken' | 'snoozed' | 'skipped' | 'outOfStock' | 'stopped';

/** آخر إجراء على جرعة مع نسخة ما قبله، ليُعرض شريط «تراجع» لثوانٍ ويُعاد كل شيء بلمسة. */
export interface DoseActionRecord {
  id: string;
  kind: DoseActionKind;
  /** اسم الدواء. */
  title: string;
  /** الوقت الجديد بعد التأجيل. */
  snoozedUntil?: Date;
  date: Date;
  /** العناصر كما كانت قبل الإجراء (تُستبدل عند التراجع). */
  previousItems: ReminderItem[];
  /** العناصر التي حُذفت بالإجراء (تُعاد عند التراجع): الجرعات المعلّقة لدواء أوقفه الطبيب. */
  removedItems: ReminderItem[];
  /** بطاقات الأدوية كما كانت قبل الإجراء. */
  previousMedications: MedicationInfo[];
}

/** رسالة شريط التأكيد بعد الإجراء. */
export function doseActionTitle(action: DoseActionRecord): string {
  switch (action.kind) {
    case 'taken':
      return `تم تسجيل تناول ${action.title}`;
    case 'snoozed':
      return action.snoozedUntil ? `سنذكّرك بـ${action.title} الساعة ${action.snoozedUntil.toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })}` : `تم تأجيل ${action.title}`;
    case 'skipped':
      return `تم تخطي ${action.title}`;
    case 'outOfStock':
      return `سُجّل نفاد ${action.title}؛ أعد صرفه عندما يتوفر`;
    case 'stopped':
      return `أُوقف ${action.title} بأمر الطبيب؛ لن نذكّرك به بعد الآن`;
  }
}

interface StoreValue {
  isReady: boolean;
  hasCompletedOnboarding: boolean;
  completeOnboarding: () => void;
  account: Account | null;
  snapshot: Snapshot;
  /** تفضيلات التطبيق (من اللقطة أو الافتراضية). */
  settings: AppSettings;
  /** المرفقات المحلية لكل عنصر (لا تُرفع إلى السحاب كما في iOS). */
  attachments: Record<string, Attachment[]>;
  syncStatus: SyncStatus;
  cloudAvailable: boolean;
  /** معرّف المالك الحالي (uid أو guest) لمفاتيح التخزين المحلية الخاصة بالميزات. */
  owner: string | null;
  // الحساب
  signIn: (email: string, password: string) => Promise<string | null>;
  /** تسجيل الدخول عبر Google؛ يعيد رسالة خطأ، أو null عند النجاح أو الإلغاء. */
  signInWithGoogle: () => Promise<string | null>;
  /** هل زر Google متاح في هذا البناء؟ */
  googleSignInAvailable: boolean;
  register: (name: string, email: string, password: string) => Promise<string | null>;
  resetPassword: (email: string) => Promise<string | null>;
  continueAsGuest: () => void;
  signOut: () => Promise<void>;
  // البيانات
  saveProfile: (profile: Partial<MedicalProfile>) => void;
  markTaken: (id: string) => void;
  /** يؤجل الجرعة بعدد دقائق (ربع ساعة افتراضياً) من الآن أو من موعدها الأصلي إن لم يحن بعد (HomeModel.snooze في iOS). */
  snooze: (id: string, minutes?: number) => void;
  /** يتخطّى الجرعة مع سبب اختياري يُحفظ في `skipReason`. */
  skip: (id: string, reason?: SkipReason) => void;
  /** «نفد المخزون»: تُسجَّل الجرعة متخطاة بهذا السبب ويُصفَّر مخزون الدواء ليظهر تنبيه إعادة الصرف (HomeModel.reportOutOfStock في iOS). */
  reportOutOfStock: (id: string) => void;
  /**
   * «أوقفت الدواء بأمر الطبيب»: يُنهي العلاج بسبب `stoppedByDoctor` مع ملاحظة اختيارية، يسجّل الجرعة الحالية
   * متخطاة بهذا السبب، ويحذف بقية الجرعات المعلّقة؛ يبقى الدواء وسجله (HomeModel.stopMedication في iOS).
   */
  stopMedication: (name: string, options?: { doseId?: string; note?: string }) => void;
  /** آخر إجراء على جرعة (لشريط التأكيد والتراجع)؛ يُمسح بعد ثوانٍ أو عند التراجع. */
  lastDoseAction: DoseActionRecord | null;
  undoLastDoseAction: () => void;
  clearLastDoseAction: () => void;
  addMedication: (medication: NewMedication) => void;
  /** يحذف بطاقة الدواء وجرعاته القادمة فقط (السجل السابق يبقى). */
  deleteMedication: (name: string) => void;
  /** يحذف الدواء وكل جرعاته (HomeModel.removeMedication في iOS). */
  removeMedicationCompletely: (name: string) => void;
  updateMedication: (info: MedicationInfo) => void;
  /** تعبئة كاملة؛ تستأنف العلاج إن كان المستخدم قد أعلن انتهاءه (HomeModel.refillMedication في iOS). */
  refillMedication: (name: string) => void;
  /** «انتهى العلاج»: يعلّم الدواء منتهياً ويحذف جرعاته المعلّقة ويبقي سجله (HomeModel.finishCourse في iOS). */
  finishCourse: (name: string) => void;
  /** استئناف دواء أُعلن انتهاؤه دون تغيير مخزونه (HomeModel.resumeCourse في iOS). */
  resumeCourse: (name: string) => void;
  shiftUpcomingDoses: (name: string, minutes: number) => void;
  // المواعيد والعناصر
  addAppointment: (appointment: NewAppointment) => ReminderItem;
  addItems: (items: ReminderItem[]) => void;
  replaceItem: (item: ReminderItem) => void;
  removeItem: (id: string) => void;
  setReminderLeadTime: (id: string, seconds: number | undefined) => void;
  // المرفقات (محلية)
  addAttachment: (itemId: string, attachment: Attachment) => void;
  removeAttachment: (itemId: string, attachmentId: string) => void;
  // شركاء الرعاية
  addCaregiver: (caregiver: Caregiver) => void;
  updateCaregiver: (caregiver: Caregiver) => void;
  removeCaregiver: (id: string) => void;
  replaceCaregivers: (caregivers: Caregiver[]) => void;
  // النطاق الآمن والإعدادات
  setSafeZone: (zone: SafeZone | null) => void;
  updateSettings: (change: Partial<AppSettings>) => void;
  /** يستبدل كل البيانات (استعادة نسخة احتياطية). */
  replaceSnapshot: (snapshot: Snapshot) => void;
}

const StoreContext = createContext<StoreValue | null>(null);

const ONBOARDING_KEY = 'jorah.onboardingDone';
const GUEST_KEY = 'jorah.guest';
const snapshotKey = (owner: string) => `jorah.snapshot.${owner}`;
const attachmentsKey = (owner: string) => `jorah.attachments.${owner}`;
const SNOOZE_MS = 15 * 60 * 1000;
const EMPTY_SNAPSHOT = emptySnapshot();

export function StoreProvider({ children }: { children: ReactNode }) {
  const [isReady, setReady] = useState(false);
  const [hasCompletedOnboarding, setOnboarding] = useState(false);
  const [account, setAccount] = useState<Account | null>(null);
  /** البيانات موسومة بمالكها، فلا تظهر بيانات حساب تحت حساب آخر أثناء التبديل. `dirty` = تعديل محلي لم يُحفظ بعد. */
  const [stored, setStored] = useState<{ owner: string | null; data: Snapshot; dirty: boolean }>(() => ({
    owner: null,
    data: emptySnapshot(),
    dirty: false,
  }));
  const [cloudStatus, setCloudStatus] = useState<{ uid: string | null; status: SyncStatus }>({ uid: null, status: { kind: 'local' } });
  const [attachments, setAttachments] = useState<Record<string, Attachment[]>>({});

  /** مالك البيانات المحلية الحالية: معرّف الحساب أو «guest»؛ لكل حساب نسخته فلا تختلط البيانات. */
  const owner = account?.uid ?? (account?.isGuest ? 'guest' : null);
  const snapshot = useMemo(() => (owner && stored.owner === owner ? stored.data : EMPTY_SNAPSHOT), [owner, stored]);
  const uid = account?.uid ?? null;
  const syncStatus = useMemo<SyncStatus>(
    () => (!db || !uid ? { kind: 'local' } : cloudStatus.uid === uid ? cloudStatus.status : { kind: 'syncing' }),
    [uid, cloudStatus]
  );
  /** وقت آخر تعديل محلي؛ يُقارن بلقطة السحاب حتى لا تمحو نسخة أقدم تعديلاً أحدث. */
  const lastLocalChange = useRef(0);
  const uploadTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  /** لا يُرفع شيء قبل أول قراءة من السحاب، حتى لا تُستبدل بيانات الحساب بنسخة محلية فارغة. */
  const cloudLoadedFor = useRef<string | null>(null);
  /** وصلت نسخة السحاب لهذا الحساب فعلاً (فلا تستبدلها النسخة المحلية إن تأخر تحميلها). */
  const remoteAppliedFor = useRef<string | null>(null);
  /** حمّلنا النسخة المحلية لهذا المالك. */
  const localLoadedFor = useRef<string | null>(null);
  /** حساب بلا لقطة سحابية ينتظر اكتمال التحميل المحلي ليرفعه كأول نسخة. */
  const pendingFirstUpload = useRef<string | null>(null);
  const uploadRef = useRef<((next: Snapshot, uid: string) => Promise<void>) | null>(null);
  const snapshotRef = useRef(snapshot);
  useEffect(() => {
    snapshotRef.current = snapshot;
  }, [snapshot]);

  // MARK: الإقلاع

  useEffect(() => {
    (async () => {
      const [onboarding, guest] = await Promise.all([AsyncStorage.getItem(ONBOARDING_KEY), AsyncStorage.getItem(GUEST_KEY)]);
      setOnboarding(onboarding === '1');
      if (!auth) {
        if (guest === '1') setAccount({ uid: null, email: null, displayName: 'ضيف', isGuest: true });
        setReady(true);
        return;
      }
      onAuthStateChanged(auth, async (user) => {
        if (user) {
          // جلسة حقيقية قائمة: علامة «ضيف» القديمة لا يجوز أن تطغى عليها، فتُمسح هنا أيضاً.
          await AsyncStorage.removeItem(GUEST_KEY).catch(() => {});
          setAccount({
            uid: user.uid,
            email: user.email,
            displayName: user.displayName || user.email?.split('@')[0] || 'مستخدم جرعة',
            isGuest: false,
          });
        } else {
          // تُقرأ العلامة وقت الحدث لا وقت الإقلاع، حتى لا يعود الحساب «ضيفاً» بعد تسجيل خروج حقيقي.
          const isGuestNow = (await AsyncStorage.getItem(GUEST_KEY).catch(() => null)) === '1';
          setAccount(isGuestNow ? { uid: null, email: null, displayName: 'ضيف', isGuest: true } : null);
        }
        setReady(true);
      });

    })();
  }, []);

  // MARK: البيانات المحلية لكل حساب

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    localLoadedFor.current = null;
    (async () => {
      const [saved, savedAttachments] = await Promise.all([AsyncStorage.getItem(snapshotKey(owner)), AsyncStorage.getItem(attachmentsKey(owner))]);
      let next = normalizeSnapshot(saved ? (JSON.parse(saved) as Snapshot) : null);
      // أول دخول بحساب: تنتقل بيانات الضيف إليه إن لم يكن له نسخة على هذا الجهاز.
      if (!saved && owner !== 'guest') {
        const guestData = await AsyncStorage.getItem(snapshotKey('guest'));
        if (guestData) next = normalizeSnapshot(JSON.parse(guestData) as Snapshot);
      }
      if (cancelled) return;
      try {
        setAttachments(savedAttachments ? (JSON.parse(savedAttachments) as Record<string, Attachment[]>) : {});
      } catch {
        setAttachments({});
      }
      localLoadedFor.current = owner;
      // إن وصلت نسخة السحاب أولاً فهي الأحدث، فلا تُستبدل بالنسخة المحلية.
      if (remoteAppliedFor.current !== owner) setStored({ owner, data: next, dirty: false });
      if (pendingFirstUpload.current === owner) {
        pendingFirstUpload.current = null;
        uploadRef.current?.({ ...next, updatedAt: isoDate(new Date()) }, owner);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [owner]);

  // MARK: المزامنة السحابية (نفس مستند تطبيق iOS)

  const upload = useCallback(async (next: Snapshot, uid: string) => {
    if (!db) return;
    setCloudStatus({ uid, status: { kind: 'syncing' } });
    try {
      await setDoc(doc(db, `users/${uid}/data/snapshot`), {
        json: JSON.stringify(next),
        updatedAt: serverTimestamp(),
        schemaVersion: 1,
      });
      setCloudStatus({ uid, status: { kind: 'synced', at: new Date() } });
    } catch (error) {
      setCloudStatus({ uid, status: { kind: 'failed', message: (error as Error).message } });
    }
  }, []);
  useEffect(() => {
    uploadRef.current = upload;
  }, [upload]);

  useEffect(() => {
    if (!db || !uid) return;
    cloudLoadedFor.current = null;
    remoteAppliedFor.current = null;
    const unsubscribe = onSnapshot(
      doc(db, `users/${uid}/data/snapshot`),
      (document) => {
        // تجاهل صدى كتابتنا قبل تأكيد الخادم.
        if (document.metadata.hasPendingWrites) return;
        const json = document.data()?.json as string | undefined;
        if (!json) {
          // لا لقطة لهذا الحساب بعد: نرفع ما على الجهاز كأول نسخة.
          cloudLoadedFor.current = uid;
          if (localLoadedFor.current === uid) {
            upload({ ...snapshotRef.current, updatedAt: isoDate(new Date()) }, uid);
          } else {
            pendingFirstUpload.current = uid;
          }
          return;
        }
        try {
          const remote = normalizeSnapshot(JSON.parse(json) as Snapshot);
          const remoteTime = new Date(remote.updatedAt).getTime();
          cloudLoadedFor.current = uid;
          remoteAppliedFor.current = uid;
          // السحاب يفوز ما لم يكن لدينا تعديل محلي أحدث لم يُرفع بعد.
          if (remoteTime >= lastLocalChange.current) {
            setStored({ owner: uid, data: remote, dirty: false });
            AsyncStorage.setItem(snapshotKey(uid), json);
          }
          setCloudStatus({ uid, status: { kind: 'synced', at: new Date() } });
        } catch {
          setCloudStatus({ uid, status: { kind: 'failed', message: 'تعذرت قراءة بيانات السحاب.' } });
        }
      },
      (error) => setCloudStatus({ uid, status: { kind: 'failed', message: error.message } })
    );
    return unsubscribe;
  }, [uid, upload]);

  /** يطبّق تعديلاً محلياً على بيانات المالك الحالي فقط. */
  const mutate = useCallback(
    (change: (current: Snapshot) => Snapshot) => {
      if (!owner) return;
      setStored((current) =>
        current.owner !== owner ? current : { owner, data: { ...change(current.data), updatedAt: isoDate(new Date()) }, dirty: true }
      );
    },
    [owner]
  );

  // كل تعديل محلي يُحفظ فوراً على الجهاز ويُرفع إلى السحاب بعد ثانيتين من آخر تغيير.
  useEffect(() => {
    if (!stored.dirty || !stored.owner || stored.owner !== owner) return;
    const data = stored.data;
    lastLocalChange.current = new Date(data.updatedAt).getTime();
    AsyncStorage.setItem(snapshotKey(stored.owner), JSON.stringify(data));
    if (uid && stored.owner === uid && cloudLoadedFor.current === uid) {
      if (uploadTimer.current) clearTimeout(uploadTimer.current);
      uploadTimer.current = setTimeout(() => upload(data, uid), 2000);
    }
  }, [stored, owner, uid, upload]);

  // MARK: الحساب

  const signIn = useCallback(async (email: string, password: string) => {
    if (!auth) return 'تسجيل الدخول يحتاج إعداد Firebase (راجع ملف .env.example).';
    try {
      await signInWithEmailAndPassword(auth, email.trim().toLowerCase(), password);
      await AsyncStorage.removeItem(GUEST_KEY);
      return null;
    } catch (error) {
      return arabicAuthError(error);
    }
  }, []);

  const signInWithGoogle = useCallback(async () => {
    if (!auth) return 'تسجيل الدخول يحتاج إعداد Firebase (راجع ملف .env.example).';
    const result = await googleSignIn(auth);
    if (result.status === 'error') return result.message;
    if (result.status === 'success') await AsyncStorage.removeItem(GUEST_KEY);
    return null;
  }, []);

  const register = useCallback(async (name: string, email: string, password: string) => {
    if (!auth) return 'إنشاء الحساب يحتاج إعداد Firebase (راجع ملف .env.example).';
    try {
      const result = await createUserWithEmailAndPassword(auth, email.trim().toLowerCase(), password);
      await updateProfile(result.user, { displayName: name.trim() });
      await AsyncStorage.removeItem(GUEST_KEY);
      setAccount({ uid: result.user.uid, email: result.user.email, displayName: name.trim(), isGuest: false });
      return null;
    } catch (error) {
      return arabicAuthError(error);
    }
  }, []);

  const resetPassword = useCallback(async (email: string) => {
    if (!auth) return 'استعادة كلمة المرور تحتاج إعداد Firebase.';
    try {
      await sendPasswordResetEmail(auth, email.trim().toLowerCase());
      return null;
    } catch (error) {
      return arabicAuthError(error);
    }
  }, []);

  const continueAsGuest = useCallback(() => {
    AsyncStorage.setItem(GUEST_KEY, '1');
    setAccount({ uid: null, email: null, displayName: 'ضيف', isGuest: true });
  }, []);

  const signOut = useCallback(async () => {
    if (uploadTimer.current) clearTimeout(uploadTimer.current);
    await AsyncStorage.removeItem(GUEST_KEY);
    if (auth?.currentUser) await firebaseSignOut(auth);
    await signOutOfGoogle();
    setAccount(null);
    if (Platform.OS !== 'web') await Notifications.cancelAllScheduledNotificationsAsync();
  }, []);

  const completeOnboarding = useCallback(() => {
    AsyncStorage.setItem(ONBOARDING_KEY, '1');
    setOnboarding(true);
  }, []);

  // MARK: الإجراءات على البيانات (مطابقة لـ HomeModel في iOS)

  const saveProfile = useCallback(
    (profile: Partial<MedicalProfile>) =>
      mutate((current) => ({
        ...current,
        profile: { name: '', ageGroup: 'from40To59', conditions: [], ...(current.profile ?? {}), ...profile },
      })),
    [mutate]
  );

  const updateItem = useCallback(
    (id: string, change: (item: ReminderItem) => ReminderItem, extra?: (s: Snapshot, item: ReminderItem) => Snapshot) =>
      mutate((current) => {
        const item = current.items.find((candidate) => candidate.id === id);
        if (!item) return current;
        let next: Snapshot = { ...current, items: current.items.map((candidate) => (candidate.id === id ? change(candidate) : candidate)) };
        if (extra) next = extra(next, item);
        return next;
      }),
    [mutate]
  );

  const [lastDoseAction, setLastDoseAction] = useState<DoseActionRecord | null>(null);
  const clearLastDoseAction = useCallback(() => setLastDoseAction(null), []);

  /**
   * ينفّذ إجراءً على جرعة ويحتفظ بنسخة ما قبله للتراجع. `change` يعيد اللقطة الجديدة اعتماداً على الجرعة الحالية،
   * ولا يُسجَّل شيء إن أعاد `null` (الجرعة ليست في الحالة المناسبة).
   */
  const performDoseAction = useCallback(
    (
      id: string,
      kind: DoseActionKind,
      change: (snapshot: Snapshot, item: ReminderItem) => { snapshot: Snapshot; removedItems?: ReminderItem[]; snoozedUntil?: Date } | null
    ) => {
      if (!owner) return;
      setStored((current) => {
        if (current.owner !== owner) return current;
        const item = current.data.items.find((candidate) => candidate.id === id);
        if (!item) return current;
        const result = change(current.data, item);
        if (!result) return current;
        const previousMedications = current.data.medications.filter((m) => m.name === item.title);
        setLastDoseAction({
          id: newID(),
          kind,
          title: item.title,
          snoozedUntil: result.snoozedUntil,
          date: new Date(),
          previousItems: [item],
          removedItems: result.removedItems ?? [],
          previousMedications,
        });
        return { owner, data: { ...result.snapshot, updatedAt: isoDate(new Date()) }, dirty: true };
      });
    },
    [owner]
  );

  const replaceItemIn = (snapshot: Snapshot, next: ReminderItem): Snapshot => ({
    ...snapshot,
    items: snapshot.items.map((candidate) => (candidate.id === next.id ? next : candidate)),
  });

  const markTaken = useCallback(
    (id: string) =>
      performDoseAction(id, 'taken', (snapshot, item) => {
        if (item.status === 'taken') return null;
        return {
          snapshot: {
            ...replaceItemIn(snapshot, { ...item, status: 'taken', completedAt: isoDate(new Date()), skipReason: null }),
            // خصم حبة من مخزون الدواء كما في iOS.
            medications: snapshot.medications.map((medication) =>
              medication.name === item.title ? { ...medication, remainingCount: Math.max(0, medication.remainingCount - 1) } : medication
            ),
          },
        };
      }),
    [performDoseAction]
  );

  const snooze = useCallback(
    (id: string, minutes = SNOOZE_MS / 60000) =>
      performDoseAction(id, 'snoozed', (snapshot, item) => {
        if (item.status !== 'pending') return null;
        // الجرعة المستحقة أو الفائتة تُؤجَّل من الآن، أما التي لم يحن وقتها فتُؤجَّل عن موعدها الأصلي.
        const base = Math.max(new Date(item.time).getTime(), Date.now());
        const until = new Date(base + Math.max(1, minutes) * 60000);
        return {
          snapshot: replaceItemIn(snapshot, { ...item, time: isoDate(until), snoozeCount: (item.snoozeCount ?? 0) + 1 }),
          snoozedUntil: until,
        };
      }),
    [performDoseAction]
  );

  const skip = useCallback(
    (id: string, reason?: SkipReason) =>
      performDoseAction(id, 'skipped', (snapshot, item) =>
        item.status !== 'pending'
          ? null
          : { snapshot: replaceItemIn(snapshot, { ...item, status: 'skipped', completedAt: isoDate(new Date()), skipReason: reason ?? null }) }
      ),
    [performDoseAction]
  );

  const reportOutOfStock = useCallback(
    (id: string) =>
      performDoseAction(id, 'outOfStock', (snapshot, item) => {
        if (item.status !== 'pending') return null;
        return {
          snapshot: {
            ...replaceItemIn(snapshot, { ...item, status: 'skipped', completedAt: isoDate(new Date()), skipReason: 'outOfStock' }),
            medications: snapshot.medications.map((medication) => (medication.name === item.title ? { ...medication, remainingCount: 0 } : medication)),
          },
        };
      }),
    [performDoseAction]
  );

  const stopMedication = useCallback(
    (name: string, options: { doseId?: string; note?: string } = {}) => {
      const now = isoDate(new Date());
      const note = options.note?.trim() || null;
      const endMedication = (snapshot: Snapshot): MedicationInfo[] =>
        snapshot.medications.map((medication) =>
          medication.name === name ? { ...medication, courseEndedAt: now, courseEndReason: 'stoppedByDoctor', courseEndNote: note } : medication
        );
      const isOtherPending = (item: ReminderItem, keepId?: string) =>
        item.type === 'medication' && item.title === name && item.status === 'pending' && item.id !== keepId;
      if (options.doseId) {
        performDoseAction(options.doseId, 'stopped', (snapshot, item) => {
          if (item.title !== name) return null;
          const removedItems = snapshot.items.filter((candidate) => isOtherPending(candidate, item.id));
          const stopped: ReminderItem =
            item.status === 'pending' ? { ...item, status: 'skipped', completedAt: now, skipReason: 'stoppedByDoctor' } : item;
          return {
            snapshot: {
              ...snapshot,
              medications: endMedication(snapshot),
              items: snapshot.items.filter((candidate) => !isOtherPending(candidate, item.id)).map((candidate) => (candidate.id === item.id ? stopped : candidate)),
            },
            removedItems,
          };
        });
        return;
      }
      mutate((current) => ({
        ...current,
        medications: endMedication(current),
        items: current.items.filter((item) => !isOtherPending(item)),
      }));
    },
    [performDoseAction, mutate]
  );

  const undoLastDoseAction = useCallback(() => {
    const action = lastDoseAction;
    if (!action) return;
    setLastDoseAction(null);
    mutate((current) => {
      const previousById = new Map(action.previousItems.map((item) => [item.id, item]));
      const existing = new Set(current.items.map((item) => item.id));
      const previousMeds = new Map(action.previousMedications.map((m) => [m.name, m]));
      return {
        ...current,
        items: [
          ...current.items.map((item) => previousById.get(item.id) ?? item),
          ...action.removedItems.filter((item) => !existing.has(item.id)),
        ],
        medications: current.medications.map((m) => previousMeds.get(m.name) ?? m),
      };
    });
  }, [lastDoseAction, mutate]);

  const addMedication = useCallback(
    (medication: NewMedication) =>
      mutate((current) => {
        const name = medication.name.trim();
        const dosage = medication.dosage.trim();
        const occurrences = medicationOccurrences({
          title: name,
          detail: dosage,
          times: medication.times,
          rule: medication.rule,
          isCritical: medication.isCritical,
        });
        const existing = current.medications.find((candidate) => candidate.name === name);
        const info: MedicationInfo = {
          ...(existing ?? {}),
          name,
          dosage,
          shape: medication.shape,
          color: medication.color,
          instruction: medication.instruction,
          // المخزون يُحفظ عند إعادة إضافة دواء موجود (كما في registerMedication في iOS).
          packageSize: existing?.packageSize ?? 30,
          remainingCount: existing?.remainingCount ?? 30,
          lowStockThreshold: existing?.lowStockThreshold ?? 5,
          isCritical: medication.isCritical,
        };
        return {
          ...current,
          medications: existing
            ? current.medications.map((candidate) => (candidate.name === name ? info : candidate))
            : [...current.medications, info],
          items: [...current.items, ...occurrences],
        };
      }),
    [mutate]
  );

  const deleteMedication = useCallback(
    (name: string) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.filter((medication) => medication.name !== name),
        // تُحذف الجرعات القادمة فقط؛ السجل السابق يبقى لإحصاء الالتزام.
        items: current.items.filter(
          (item) => !(item.type === 'medication' && item.title === name && item.status === 'pending' && new Date(item.time) > new Date())
        ),
      })),
    [mutate]
  );

  const removeMedicationCompletely = useCallback(
    (name: string) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.filter((medication) => medication.name !== name),
        items: current.items.filter((item) => !(item.type === 'medication' && item.title === name)),
      })),
    [mutate]
  );

  const updateMedication = useCallback(
    (info: MedicationInfo) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.map((medication) => (medication.name === info.name ? { ...medication, ...info } : medication)),
        items: current.items.map((item) =>
          item.type === 'medication' && item.title === info.name ? { ...item, detail: info.dosage, isCritical: info.isCritical } : item
        ),
      })),
    [mutate]
  );

  const refillMedication = useCallback(
    (name: string) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.map((medication) =>
          medication.name === name ? { ...medication, remainingCount: medication.packageSize, courseEndedAt: null, courseEndReason: null, courseEndNote: null } : medication
        ),
      })),
    [mutate]
  );

  const finishCourse = useCallback(
    (name: string) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.map((medication) =>
          medication.name === name ? { ...medication, courseEndedAt: isoDate(new Date()), courseEndReason: 'finished', courseEndNote: null } : medication
        ),
        // تُحذف الجرعات المعلّقة (القادمة والفائتة بلا تأكيد) فلا تُطلب من جديد؛ المأخوذة والمتخطاة تبقى للسجل.
        items: current.items.filter((item) => !(item.type === 'medication' && item.title === name && item.status === 'pending')),
      })),
    [mutate]
  );

  const resumeCourse = useCallback(
    (name: string) =>
      mutate((current) => ({
        ...current,
        medications: current.medications.map((medication) =>
          medication.name === name ? { ...medication, courseEndedAt: null, courseEndReason: null, courseEndNote: null } : medication
        ),
      })),
    [mutate]
  );

  const shiftUpcomingDoses = useCallback(
    (name: string, minutes: number) =>
      mutate((current) => {
        const now = Date.now();
        return {
          ...current,
          items: current.items.map((item) =>
            item.type === 'medication' && item.title === name && item.status === 'pending' && new Date(item.time).getTime() > now
              ? { ...item, time: isoDate(new Date(new Date(item.time).getTime() + minutes * 60000)) }
              : item
          ),
        };
      }),
    [mutate]
  );

  const addItems = useCallback(
    (items: ReminderItem[]) => {
      if (!items.length) return;
      mutate((current) => ({ ...current, items: [...current.items, ...items] }));
    },
    [mutate]
  );

  const addAppointment = useCallback(
    (appointment: NewAppointment) => {
      const item: ReminderItem = {
        id: newID(),
        title: appointment.title.trim(),
        detail: appointment.detail.trim(),
        time: isoDate(appointment.time),
        type: 'appointment',
        status: 'pending',
        isCritical: false,
        snoozeCount: 0,
        ...(appointment.location?.trim() ? { location: appointment.location.trim() } : {}),
        ...(appointment.notes?.trim() ? { notes: appointment.notes.trim() } : {}),
        ...(appointment.reminderLeadTime != null ? { reminderLeadTime: appointment.reminderLeadTime } : {}),
        ...(appointment.hospitalRecordID ? { hospitalRecordID: appointment.hospitalRecordID } : {}),
      };
      addItems([item]);
      return item;
    },
    [addItems]
  );

  const replaceItem = useCallback(
    (item: ReminderItem) => mutate((current) => ({ ...current, items: current.items.map((candidate) => (candidate.id === item.id ? item : candidate)) })),
    [mutate]
  );

  const removeItem = useCallback(
    (id: string) => mutate((current) => ({ ...current, items: current.items.filter((item) => item.id !== id) })),
    [mutate]
  );

  const setReminderLeadTime = useCallback(
    (id: string, seconds: number | undefined) =>
      updateItem(id, (item) => {
        const next = { ...item };
        if (seconds == null) delete next.reminderLeadTime;
        else next.reminderLeadTime = seconds;
        return next;
      }),
    [updateItem]
  );

  const persistAttachments = useCallback(
    (change: (current: Record<string, Attachment[]>) => Record<string, Attachment[]>) => {
      if (!owner) return;
      setAttachments((current) => {
        const next = change(current);
        AsyncStorage.setItem(attachmentsKey(owner), JSON.stringify(next));
        return next;
      });
    },
    [owner]
  );

  const addAttachment = useCallback(
    (itemId: string, attachment: Attachment) => persistAttachments((current) => ({ ...current, [itemId]: [...(current[itemId] ?? []), attachment] })),
    [persistAttachments]
  );

  const removeAttachment = useCallback(
    (itemId: string, attachmentId: string) =>
      persistAttachments((current) => ({ ...current, [itemId]: (current[itemId] ?? []).filter((attachment) => attachment.id !== attachmentId) })),
    [persistAttachments]
  );

  const addCaregiver = useCallback((caregiver: Caregiver) => mutate((current) => ({ ...current, caregivers: [...current.caregivers, caregiver] })), [mutate]);
  const updateCaregiver = useCallback(
    (caregiver: Caregiver) =>
      mutate((current) => ({ ...current, caregivers: current.caregivers.map((candidate) => (candidate.id === caregiver.id ? caregiver : candidate)) })),
    [mutate]
  );
  const removeCaregiver = useCallback(
    (id: string) => mutate((current) => ({ ...current, caregivers: current.caregivers.filter((caregiver) => caregiver.id !== id) })),
    [mutate]
  );
  const replaceCaregivers = useCallback((caregivers: Caregiver[]) => mutate((current) => ({ ...current, caregivers })), [mutate]);

  const setSafeZone = useCallback((zone: SafeZone | null) => mutate((current) => ({ ...current, safeZone: zone })), [mutate]);

  const updateSettings = useCallback(
    (change: Partial<AppSettings>) =>
      mutate((current) => ({ ...current, settings: { ...defaultSettings(), ...(current.settings ?? {}), ...change } })),
    [mutate]
  );

  const replaceSnapshot = useCallback((next: Snapshot) => mutate(() => normalizeSnapshot(next)), [mutate]);

  const settings = useMemo<AppSettings>(() => ({ ...defaultSettings(), ...(snapshot.settings ?? {}) }), [snapshot.settings]);

  // MARK: الإشعارات

  useEffect(() => {
    if (!owner) return;
    const timer = setTimeout(() => {
      prepareNotifications().then((granted) => {
        if (granted) return syncDoseNotifications(snapshot.items);
      });
    }, 1000);
    return () => clearTimeout(timer);
  }, [owner, snapshot.items]);

  useEffect(() => {
    if (Platform.OS === 'web') return;
    const subscription = Notifications.addNotificationResponseReceivedListener((response) => {
      const itemId = response.notification.request.content.data?.itemId as string | undefined;
      if (!itemId) return;
      if (response.actionIdentifier === TAKEN_ACTION) markTaken(itemId);
      if (response.actionIdentifier === SNOOZE_ACTION) snooze(itemId);
    });
    return () => subscription.remove();
  }, [markTaken, snooze]);

  const value = useMemo<StoreValue>(
    () => ({
      isReady,
      hasCompletedOnboarding,
      completeOnboarding,
      account,
      snapshot,
      settings,
      attachments,
      syncStatus,
      cloudAvailable: isFirebaseConfigured,
      owner,
      signIn,
      signInWithGoogle,
      googleSignInAvailable: isFirebaseConfigured && isGoogleSignInAvailable(),
      register,
      resetPassword,
      continueAsGuest,
      signOut,
      saveProfile,
      markTaken,
      snooze,
      skip,
      reportOutOfStock,
      stopMedication,
      lastDoseAction,
      undoLastDoseAction,
      clearLastDoseAction,
      addMedication,
      deleteMedication,
      removeMedicationCompletely,
      updateMedication,
      refillMedication,
      finishCourse,
      resumeCourse,
      shiftUpcomingDoses,
      addAppointment,
      addItems,
      replaceItem,
      removeItem,
      setReminderLeadTime,
      addAttachment,
      removeAttachment,
      addCaregiver,
      updateCaregiver,
      removeCaregiver,
      replaceCaregivers,
      setSafeZone,
      updateSettings,
      replaceSnapshot,
    }),
    [
      isReady, hasCompletedOnboarding, completeOnboarding, account, snapshot, settings, attachments, syncStatus, owner,
      signIn, signInWithGoogle, register, resetPassword, continueAsGuest, signOut, saveProfile, markTaken, snooze, skip, reportOutOfStock, stopMedication, lastDoseAction, undoLastDoseAction, clearLastDoseAction, addMedication, deleteMedication,
      removeMedicationCompletely, updateMedication, refillMedication, finishCourse, resumeCourse, shiftUpcomingDoses, addAppointment, addItems, replaceItem, removeItem,
      setReminderLeadTime, addAttachment, removeAttachment, addCaregiver, updateCaregiver, removeCaregiver, replaceCaregivers, setSafeZone,
      updateSettings, replaceSnapshot,
    ]
  );

  return <StoreContext.Provider value={value}>{children}</StoreContext.Provider>;
}

export function useStore(): StoreValue {
  const value = useContext(StoreContext);
  if (!value) throw new Error('useStore must be used inside StoreProvider');
  return value;
}

// MARK: - مشتقات للعرض

export function useToday(date: Date) {
  const { snapshot } = useStore();
  const dayKey = date.toDateString();
  return useMemo(() => {
    const items = snapshot.items
      .filter((item) => new Date(item.time).toDateString() === dayKey)
      .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
    const doses = items.filter((item) => item.type === 'medication');
    return {
      items,
      doses,
      appointments: items.filter((item) => item.type === 'appointment'),
      takenCount: doses.filter((item) => item.status === 'taken').length,
      nextDue: doses.find((item) => item.status === 'pending'),
    };
  }, [snapshot.items, dayKey]);
}
