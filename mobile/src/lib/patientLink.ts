import AsyncStorage from '@react-native-async-storage/async-storage';
import { useCallback, useEffect, useSyncExternalStore } from 'react';

import { useStore } from './store';

/** مريض ربط هذا الجهاز حسابه به عبر رمز الدعوة (PatientLink.swift)؛ يتيح متابعة موقعه وتنبيهاته. */
export interface LinkedPatient {
  uid: string;
  name: string;
  code: string;
  /** تاريخ ISO 8601. */
  linkedAt: string;
}

const storageKey = (owner: string) => `jorah.linkedPatient.${owner}`;

/** مخزن صغير مشترك بين الشاشات: الحالة لكل مالك، مع مستمعين لإعادة الرسم. */
const cache = new Map<string, LinkedPatient | null>();
const loading = new Set<string>();
const listeners = new Set<() => void>();

function emit() {
  for (const listener of listeners) listener();
}

function load(owner: string) {
  if (cache.has(owner) || loading.has(owner)) return;
  loading.add(owner);
  AsyncStorage.getItem(storageKey(owner))
    .then((raw) => {
      let patient: LinkedPatient | null = null;
      if (raw) {
        try {
          const parsed = JSON.parse(raw) as Partial<LinkedPatient>;
          if (typeof parsed.uid === 'string' && typeof parsed.code === 'string') {
            patient = { uid: parsed.uid, name: parsed.name ?? 'المريض', code: parsed.code, linkedAt: parsed.linkedAt ?? new Date().toISOString() };
          }
        } catch {
          patient = null;
        }
      }
      cache.set(owner, patient);
    })
    .catch(() => cache.set(owner, null))
    .finally(() => {
      loading.delete(owner);
      emit();
    });
}

function persist(owner: string, patient: LinkedPatient | null) {
  cache.set(owner, patient);
  emit();
  if (patient) AsyncStorage.setItem(storageKey(owner), JSON.stringify(patient)).catch(() => {});
  else AsyncStorage.removeItem(storageKey(owner)).catch(() => {});
}

/** ارتباط هذا الجهاز بمريض (جهة شريك الرعاية)، محفوظاً محلياً لكل حساب. */
export function usePatientLink() {
  const { owner } = useStore();
  const subscribe = useCallback((listener: () => void) => {
    listeners.add(listener);
    return () => {
      listeners.delete(listener);
    };
  }, []);
  const patient = useSyncExternalStore(subscribe, () => (owner ? cache.get(owner) ?? null : null));
  const isLoaded = useSyncExternalStore(subscribe, () => (owner ? cache.has(owner) : true));

  useEffect(() => {
    if (owner) load(owner);
  }, [owner]);

  const link = useCallback(
    (next: LinkedPatient) => {
      if (owner) persist(owner, next);
    },
    [owner]
  );
  const unlink = useCallback(() => {
    if (owner) persist(owner, null);
  }, [owner]);

  return { patient, isLinked: patient !== null, isLoaded, link, unlink };
}
