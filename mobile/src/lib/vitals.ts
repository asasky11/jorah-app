import AsyncStorage from '@react-native-async-storage/async-storage';
import { useCallback, useEffect, useMemo, useState } from 'react';

import type { HealthSnapshot } from './healthConnect';
import { newID } from './model';
import { useStore } from './store';

/**
 * قياسات يدوية (ضغط الدم، سكر الدم، الوزن) محفوظة محلياً لكل مالك.
 * تكمّل بيانات الساعة من Health Connect (healthConnect.ts) لمن لا يملك ساعة أو جهاز قياس متصلاً.
 */

export type VitalKind = 'bloodPressure' | 'glucose' | 'weight';

export interface VitalEntry {
  id: string;
  kind: VitalKind;
  /** تاريخ ISO 8601. */
  date: string;
  /** القيمة الرئيسية: الانقباضي، أو السكر (ملغ/دل)، أو الوزن (كغ). */
  value: number;
  /** الانبساطي لضغط الدم فقط. */
  secondary?: number;
  note?: string;
}

export const vitalTitles: Record<VitalKind, string> = {
  bloodPressure: 'ضغط الدم',
  glucose: 'سكر الدم',
  weight: 'الوزن',
};

export const vitalUnits: Record<VitalKind, string> = {
  bloodPressure: 'ملم زئبق',
  glucose: 'ملغ/دل',
  weight: 'كغ',
};

export function formatVital(entry: VitalEntry): string {
  if (entry.kind === 'bloodPressure') return `${Math.round(entry.value)}/${Math.round(entry.secondary ?? 0)}`;
  return entry.kind === 'weight' ? entry.value.toFixed(1) : String(Math.round(entry.value));
}

/** يحوّل نصاً قد يحوي أرقاماً عربية أو فاصلة عشرية عربية إلى رقم. */
export function parseNumber(text: string): number | null {
  let normalized = '';
  for (const ch of text) {
    const code = ch.codePointAt(0) ?? 0;
    if (code >= 0x30 && code <= 0x39) normalized += ch;
    else if (code >= 0x0660 && code <= 0x0669) normalized += String(code - 0x0660);
    else if (code >= 0x06f0 && code <= 0x06f9) normalized += String(code - 0x06f0);
    else if (ch === '.' || ch === '٫' || ch === ',') normalized += '.';
  }
  if (!normalized || normalized === '.') return null;
  const value = Number(normalized);
  return Number.isFinite(value) ? value : null;
}

/** حدود القبول البسيطة لكل قياس. */
export function isPlausible(kind: VitalKind, value: number, secondary?: number): boolean {
  switch (kind) {
    case 'bloodPressure':
      return value >= 60 && value <= 260 && secondary !== undefined && secondary >= 30 && secondary <= 160 && secondary < value;
    case 'glucose':
      return value >= 20 && value <= 700;
    case 'weight':
      return value >= 15 && value <= 400;
  }
}

/** مستوى تنبيه بسيط للعرض (لون البطاقة)؛ ليس تشخيصاً. */
export function vitalLevel(entry: VitalEntry): 'normal' | 'elevated' | 'high' {
  switch (entry.kind) {
    case 'bloodPressure': {
      const d = entry.secondary ?? 0;
      if (entry.value >= 180 || d >= 120 || entry.value < 90) return 'high';
      if (entry.value >= 140 || d >= 90) return 'elevated';
      return 'normal';
    }
    case 'glucose':
      if (entry.value < 70 || entry.value >= 250) return 'high';
      if (entry.value >= 180) return 'elevated';
      return 'normal';
    case 'weight':
      return 'normal';
  }
}

const MAX_ENTRIES = 500;
const vitalsKey = (owner: string) => `jorah.vitals.${owner}`;

/** سجل القياسات اليدوية للمالك الحالي؛ الأحدث أولاً. */
export function useVitals(ownerOverride?: string | null) {
  const store = useStore();
  const owner = ownerOverride === undefined ? store.owner : ownerOverride;
  const [loaded, setLoaded] = useState<{ owner: string | null; entries: VitalEntry[] }>({ owner: null, entries: [] });
  const entries = useMemo(() => (loaded.owner === owner && owner !== null ? loaded.entries : []), [loaded, owner]);
  const setEntries = useCallback((next: VitalEntry[]) => setLoaded({ owner, entries: next }), [owner]);

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    (async () => {
      let saved: VitalEntry[] = [];
      try {
        const raw = await AsyncStorage.getItem(vitalsKey(owner));
        const parsed: unknown = raw ? JSON.parse(raw) : null;
        if (Array.isArray(parsed)) saved = parsed as VitalEntry[];
      } catch {
        // ملف تالف: نبدأ بسجل فارغ.
      }
      if (!cancelled) setLoaded({ owner, entries: saved });
    })();
    return () => {
      cancelled = true;
    };
  }, [owner]);

  const persist = useCallback(
    (next: VitalEntry[]) => {
      setEntries(next);
      if (owner) AsyncStorage.setItem(vitalsKey(owner), JSON.stringify(next));
    },
    [owner, setEntries]
  );

  const add = useCallback(
    (input: { kind: VitalKind; value: number; secondary?: number; note?: string }, date = new Date()) => {
      const entry: VitalEntry = { ...input, id: newID(), date: date.toISOString() };
      const next = [entry, ...entries].sort((a, b) => b.date.localeCompare(a.date));
      persist(next.length > MAX_ENTRIES ? next.slice(0, MAX_ENTRIES) : next);
      return entry;
    },
    [entries, persist]
  );

  const remove = useCallback((id: string) => persist(entries.filter((e) => e.id !== id)), [entries, persist]);

  const byKind = useCallback((kind: VitalKind) => entries.filter((e) => e.kind === kind), [entries]);
  const latest = useCallback((kind: VitalKind) => entries.find((e) => e.kind === kind), [entries]);

  return useMemo(() => ({ entries, add, remove, byKind, latest }), [entries, add, remove, byKind, latest]);
}

// MARK: - ملخص للمشاركة مع شركاء الرعاية

/**
 * ملخص المؤشرات الذي يُنشر إلى `users/{uid}/health/latest` بنفس حقول HealthShareService.swift،
 * حتى يراه شريك الرعاية في شاشة «موقع المريض» سواء كان المريض على iPhone أو أندرويد.
 */
export interface HealthSummary {
  heartRate?: number;
  heartRateAt?: string;
  restingHeartRate?: number;
  bloodOxygen?: number;
  respiratoryRate?: number;
  systolic?: number;
  diastolic?: number;
  sleepHours?: number;
}

/**
 * يبني ملخص المشاركة من بيانات Health Connect (إن وُجدت) والقياسات اليدوية.
 * ضغط الدم يؤخذ من الأحدث بين المصدرين. يُعيد null إن كانت المشاركة معطّلة أو لا توجد أي قيمة.
 */
export function buildHealthSummary(entries: VitalEntry[], shareEnabled: boolean, snapshot?: HealthSnapshot | null): HealthSummary | null {
  if (!shareEnabled) return null;
  const summary: HealthSummary = {};
  if (snapshot?.heartRate) {
    summary.heartRate = snapshot.heartRate.value;
    summary.heartRateAt = snapshot.heartRate.date;
  }
  if (snapshot?.restingHeartRate) summary.restingHeartRate = snapshot.restingHeartRate.value;
  if (snapshot?.bloodOxygen) summary.bloodOxygen = snapshot.bloodOxygen.value;
  if (snapshot?.respiratoryRate) summary.respiratoryRate = snapshot.respiratoryRate.value;
  if (snapshot?.sleep) summary.sleepHours = snapshot.sleep.asleepHours;

  const manualBP = [...entries].filter((e) => e.kind === 'bloodPressure').sort((a, b) => b.date.localeCompare(a.date))[0];
  const watchBP = snapshot?.bloodPressure;
  const bp = manualBP && (!watchBP || manualBP.date > watchBP.date) ? { systolic: manualBP.value, diastolic: manualBP.secondary ?? 0 } : watchBP ? { systolic: watchBP.systolic, diastolic: watchBP.diastolic } : null;
  if (bp) {
    summary.systolic = bp.systolic;
    summary.diastolic = bp.diastolic;
  }
  return Object.keys(summary).length > 0 ? summary : null;
}
