import { deleteDoc, doc, serverTimestamp, setDoc, Timestamp } from 'firebase/firestore';
import { useEffect, useSyncExternalStore } from 'react';

import { db, isFirebaseConfigured } from './firebase';
import { distanceMeters, type GeoPoint, type ZoneEvent } from './model';
import { setLocationSharing, setOnLocationUpdate, setOnZoneEvent, useSafeZoneMonitor } from './safeZone';
import { useStore } from './store';

/**
 * جهة المريض من Services/LocationShareService.swift: ينشر الموقع بشكل مخفف (كل دقيقة أو عند
 * التحرك ٥٠ متراً أو تغيّر حالة النطاق) وفوراً عند الخروج من النطاق.
 *
 * المسارات (مطابقة لقواعد Firestore): `users/{uid}/location/current`، `users/{uid}/location/status`،
 * `users/{uid}/locationAlerts/{eventID}`. جهة الشريك (القراءة) ليست هنا.
 */

export type ShareStatus = { kind: 'unavailable' } | { kind: 'idle' } | { kind: 'shared'; at: Date } | { kind: 'failed'; message: string };

let status: ShareStatus = isFirebaseConfigured ? { kind: 'idle' } : { kind: 'unavailable' };
let lastPublishedPoint: GeoPoint | null = null;
let lastPublishedAt: number | null = null;
let lastPublishedOutside: boolean | null = null;
let isPublishing = false;

const listeners = new Set<() => void>();
function setStatus(next: ShareStatus) {
  status = next;
  listeners.forEach((listener) => listener());
}
function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}
export const getShareStatus = () => status;
export function useShareStatus(): ShareStatus {
  return useSyncExternalStore(subscribe, getShareStatus, getShareStatus);
}

export const isShareAvailable = isFirebaseConfigured && Boolean(db);

export function shareStatusText(current: ShareStatus = status): string {
  switch (current.kind) {
    case 'unavailable':
      return 'المشاركة السحابية غير مفعّلة';
    case 'idle':
      return 'بانتظار أول تحديد للموقع';
    case 'shared':
      return `آخر إرسال ${current.at.toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })}`;
    case 'failed':
      return `تعذّر الإرسال: ${current.message}`;
  }
}

function arabicError(error: unknown): string {
  const code = (error as { code?: string })?.code ?? '';
  if (code.includes('permission-denied')) return 'رفض الخادم الكتابة؛ تأكد من تسجيل الدخول.';
  if (code.includes('unavailable') || code.includes('network')) return 'لا يوجد اتصال بالإنترنت.';
  return (error as Error)?.message ?? 'خطأ غير معروف';
}

/** القواعد تشترط اسماً من ١ إلى ٨٠ حرفاً ودقة بين ٠ و١٠٠٠٠٠ متر. */
const safeName = (name: string) => name.trim().slice(0, 80) || 'المريض';
const safeAccuracy = (accuracy: number) => Math.min(Math.max(Number.isFinite(accuracy) ? accuracy : 0, 0), 100000);

/** ينشر الموقع إن مرّ وقت كافٍ أو تحرك المريض مسافة كافية أو تغيّرت حالة النطاق. */
export async function publishIfNeeded(point: GeoPoint, accuracy: number, isOutside: boolean, uid: string, patientName: string, force = false): Promise<void> {
  if (!db) return;
  if (!force && lastPublishedAt !== null && lastPublishedPoint && lastPublishedOutside === isOutside) {
    const elapsed = (Date.now() - lastPublishedAt) / 1000;
    const moved = distanceMeters(point, lastPublishedPoint);
    if (elapsed < 60 && moved < 50) return;
  }
  if (isPublishing) return;
  isPublishing = true;
  try {
    await setDoc(
      doc(db, `users/${uid}/location/current`),
      {
        latitude: point.latitude,
        longitude: point.longitude,
        accuracy: safeAccuracy(accuracy),
        isOutsideSafeZone: isOutside,
        patientName: safeName(patientName),
        updatedAt: serverTimestamp(),
      },
      { merge: true }
    );
    lastPublishedPoint = point;
    lastPublishedAt = Date.now();
    lastPublishedOutside = isOutside;
    setStatus({ kind: 'shared', at: new Date() });
  } catch (error) {
    setStatus({ kind: 'failed', message: arabicError(error) });
  } finally {
    isPublishing = false;
  }
}

/** ينشر حدث خروج أو عودة ليصل فوراً إلى شركاء الرعاية، ثم يدفع الموقع فوراً متجاوزاً التخفيف. */
export async function publishAlert(event: ZoneEvent, uid: string, patientName: string): Promise<void> {
  if (!db) return;
  try {
    await setDoc(doc(db, `users/${uid}/locationAlerts/${event.id}`), {
      kind: event.kind,
      latitude: event.point.latitude,
      longitude: event.point.longitude,
      patientName: safeName(patientName),
      date: Timestamp.fromDate(new Date(event.date)),
    });
  } catch (error) {
    setStatus({ kind: 'failed', message: arabicError(error) });
  }
  await publishIfNeeded(event.point, 0, event.kind === 'exit', uid, patientName, true);
}

/** يعلن حالة المشاركة (تعمل أو متوقفة) ليعرف الشريك أن المريض أوقفها بدل انتظار موقع لن يصل. */
export async function setSharingStatus(isSharing: boolean, uid: string, patientName: string): Promise<void> {
  if (!db) return;
  try {
    await setDoc(doc(db, `users/${uid}/location/status`), { isSharing, patientName: safeName(patientName), updatedAt: serverTimestamp() });
  } catch {
    // غير حرج.
  }
}

/** يحذف آخر موقع منشور عند إيقاف المشاركة. */
export async function clearPublishedLocation(uid: string): Promise<void> {
  if (db) {
    try {
      await deleteDoc(doc(db, `users/${uid}/location/current`));
    } catch {
      // غير حرج.
    }
  }
  lastPublishedPoint = null;
  lastPublishedAt = null;
  lastPublishedOutside = null;
  setStatus(isShareAvailable ? { kind: 'idle' } : { kind: 'unavailable' });
}

/**
 * يُركَّب مرة واحدة في جذر التطبيق (داخل StoreProvider): عندما تكون «مشاركة الموقع مع شركاء الرعاية»
 * مفعّلة والمستخدم مسجّل بحساب سحابي، يربط تحديثات المراقب بالنشر إلى Firestore ويعلن حالة المشاركة.
 */
export function usePatientLocationPublisher(): void {
  const { settings, account, snapshot } = useStore();
  useSafeZoneMonitor();
  const uid = account?.uid ?? null;
  const enabled = settings.shareLocationWithCaregivers && Boolean(uid) && isShareAvailable;
  const patientName = safeName(snapshot.profile?.name || account?.displayName || '');

  useEffect(() => {
    setLocationSharing(enabled);
    if (!uid || !isShareAvailable) return;
    setSharingStatus(enabled, uid, patientName);
    if (!enabled) clearPublishedLocation(uid);
  }, [enabled, uid, patientName]);

  useEffect(() => {
    if (!enabled || !uid) {
      setOnLocationUpdate(null);
      setOnZoneEvent(null);
      return;
    }
    setOnLocationUpdate((point, accuracy, isOutside) => {
      publishIfNeeded(point, accuracy, isOutside, uid, patientName);
    });
    setOnZoneEvent((event) => {
      publishAlert(event, uid, patientName);
    });
    return () => {
      setOnLocationUpdate(null);
      setOnZoneEvent(null);
    };
  }, [enabled, uid, patientName]);
}
