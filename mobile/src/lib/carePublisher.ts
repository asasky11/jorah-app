import { deleteDoc, doc, serverTimestamp, setDoc } from 'firebase/firestore';
import { useEffect, useRef } from 'react';

import { db } from './firebase';
import { isoDate, type MedicalProfile, type ReminderItem } from './model';
import { useStore } from './store';
import { useHealthConnect } from './healthConnect';
import { buildHealthSummary, useVitals } from './vitals';

/**
 * جهة المريض من CareShareService.swift وHealthShareService.swift:
 * ينشر ملخص الجدول إلى `users/{uid}/care/summary` بعد كل تغيير (مع مهلة دمج ثانيتين)،
 * وملخص المؤشرات الصحية إلى `users/{uid}/health/latest` عند تفعيل المشاركة.
 */

const APPOINTMENTS_WINDOW_DAYS = 14;

interface PublishedSummary {
  patientName: string;
  isAlzheimerModeEnabled: boolean;
  items: ReminderItem[];
  lastConfirmation: string | null;
  updatedAt: string;
}

export function buildCareSummary(items: ReminderItem[], profile: MedicalProfile | null | undefined, patientName: string, now = new Date()): PublishedSummary {
  const startOfDay = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const horizon = now.getTime() + APPOINTMENTS_WINDOW_DAYS * 86400000;
  const shared = items
    .filter((item) => {
      const t = new Date(item.time);
      if (item.type === 'medication') return t.toDateString() === now.toDateString();
      return item.status === 'pending' && t.getTime() >= startOfDay && t.getTime() <= horizon;
    })
    .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
  const confirmations = items.filter((item) => item.status === 'taken' && item.completedAt).map((item) => new Date(item.completedAt as string).getTime());
  return {
    patientName,
    isAlzheimerModeEnabled: profile?.isAlzheimerModeEnabled === true,
    items: shared,
    lastConfirmation: confirmations.length ? isoDate(new Date(Math.max(...confirmations))) : null,
    updatedAt: isoDate(now),
  };
}

const equivalenceKey = (summary: PublishedSummary) =>
  JSON.stringify([summary.patientName, summary.isAlzheimerModeEnabled, summary.items, summary.lastConfirmation]);

/** يُركَّب مرة واحدة في جذر التطبيق. */
export function useCarePublisher(): void {
  const { account, snapshot, settings, owner } = useStore();
  const { entries } = useVitals(owner);
  const { snapshot: healthSnapshot } = useHealthConnect();
  const uid = account?.uid ?? null;
  const patientName = (snapshot.profile?.name?.trim() || account?.displayName || 'المريض').slice(0, 80);
  const lastKey = useRef<string | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    if (!db || !uid) return;
    const summary = buildCareSummary(snapshot.items, snapshot.profile, patientName);
    const key = equivalenceKey(summary);
    if (key === lastKey.current) return;
    if (timer.current) clearTimeout(timer.current);
    const database = db;
    timer.current = setTimeout(async () => {
      try {
        await setDoc(doc(database, 'users', uid, 'care', 'summary'), {
          json: JSON.stringify(summary),
          patientName,
          updatedAt: serverTimestamp(),
        });
        lastKey.current = key;
      } catch (error) {
        console.warn('تعذر نشر ملخص الرعاية:', error);
      }
    }, 2000);
    return () => {
      if (timer.current) clearTimeout(timer.current);
    };
  }, [uid, snapshot.items, snapshot.profile, patientName]);

  useEffect(() => {
    if (!db || !uid) return;
    const database = db;
    const summary = buildHealthSummary(entries, settings.shareHealthWithCaregivers, healthSnapshot);
    const reference = doc(database, 'users', uid, 'health', 'latest');
    (async () => {
      try {
        if (!summary) {
          if (!settings.shareHealthWithCaregivers) await deleteDoc(reference).catch(() => {});
          return;
        }
        // استبدال كامل (دون دمج) كما في iOS حتى تختفي القيم التي لم تعد متوفرة.
        const { heartRateAt, ...numbers } = summary;
        await setDoc(reference, {
          ...numbers,
          ...(heartRateAt ? { heartRateAt: new Date(heartRateAt) } : {}),
          patientName,
          updatedAt: serverTimestamp(),
        });
      } catch (error) {
        console.warn('تعذر نشر الملخص الصحي:', error);
      }
    })();
  }, [uid, entries, settings.shareHealthWithCaregivers, patientName, healthSnapshot]);
}
