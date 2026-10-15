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
import {
  emptySnapshot,
  isoDate,
  medicationOccurrences,
  type MedicalProfile,
  type MedicationInfo,
  type ReminderItem,
  type RepeatRule,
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

interface StoreValue {
  isReady: boolean;
  hasCompletedOnboarding: boolean;
  completeOnboarding: () => void;
  account: Account | null;
  snapshot: Snapshot;
  syncStatus: SyncStatus;
  cloudAvailable: boolean;
  // الحساب
  signIn: (email: string, password: string) => Promise<string | null>;
  register: (name: string, email: string, password: string) => Promise<string | null>;
  resetPassword: (email: string) => Promise<string | null>;
  continueAsGuest: () => void;
  signOut: () => Promise<void>;
  // البيانات
  saveProfile: (profile: Partial<MedicalProfile>) => void;
  markTaken: (id: string) => void;
  snooze: (id: string) => void;
  skip: (id: string) => void;
  addMedication: (medication: NewMedication) => void;
  deleteMedication: (name: string) => void;
}

const StoreContext = createContext<StoreValue | null>(null);

const ONBOARDING_KEY = 'jorah.onboardingDone';
const GUEST_KEY = 'jorah.guest';
const snapshotKey = (owner: string) => `jorah.snapshot.${owner}`;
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
      onAuthStateChanged(auth, (user) => {
        if (user) {
          setAccount({
            uid: user.uid,
            email: user.email,
            displayName: user.displayName || user.email?.split('@')[0] || 'مستخدم جرعة',
            isGuest: false,
          });
        } else {
          setAccount(guest === '1' ? { uid: null, email: null, displayName: 'ضيف', isGuest: true } : null);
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
      const saved = await AsyncStorage.getItem(snapshotKey(owner));
      let next = saved ? (JSON.parse(saved) as Snapshot) : emptySnapshot();
      // أول دخول بحساب: تنتقل بيانات الضيف إليه إن لم يكن له نسخة على هذا الجهاز.
      if (!saved && owner !== 'guest') {
        const guestData = await AsyncStorage.getItem(snapshotKey('guest'));
        if (guestData) next = JSON.parse(guestData) as Snapshot;
      }
      if (cancelled) return;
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
          const remote = JSON.parse(json) as Snapshot;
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

  const markTaken = useCallback(
    (id: string) =>
      updateItem(
        id,
        (item) => (item.status === 'taken' ? item : { ...item, status: 'taken', completedAt: isoDate(new Date()) }),
        (snapshot, item) =>
          item.status === 'taken'
            ? snapshot
            : {
                ...snapshot,
                // خصم حبة من مخزون الدواء كما في iOS.
                medications: snapshot.medications.map((medication) =>
                  medication.name === item.title
                    ? { ...medication, remainingCount: Math.max(0, medication.remainingCount - 1) }
                    : medication
                ),
              }
      ),
    [updateItem]
  );

  const snooze = useCallback(
    (id: string) =>
      updateItem(id, (item) => {
        if (item.status !== 'pending') return item;
        const base = Math.max(new Date(item.time).getTime(), Date.now());
        return { ...item, time: isoDate(new Date(base + SNOOZE_MS)), snoozeCount: (item.snoozeCount ?? 0) + 1 };
      }),
    [updateItem]
  );

  const skip = useCallback(
    (id: string) => updateItem(id, (item) => ({ ...item, status: 'skipped', completedAt: isoDate(new Date()) })),
    [updateItem]
  );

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
      syncStatus,
      cloudAvailable: isFirebaseConfigured,
      signIn,
      register,
      resetPassword,
      continueAsGuest,
      signOut,
      saveProfile,
      markTaken,
      snooze,
      skip,
      addMedication,
      deleteMedication,
    }),
    [isReady, hasCompletedOnboarding, completeOnboarding, account, snapshot, syncStatus, signIn, register, resetPassword, continueAsGuest, signOut, saveProfile, markTaken, snooze, skip, addMedication, deleteMedication]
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
