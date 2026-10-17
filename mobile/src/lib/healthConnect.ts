import AsyncStorage from '@react-native-async-storage/async-storage';
import { useCallback, useEffect, useMemo, useSyncExternalStore } from 'react';
import { AppState, Linking, Platform } from 'react-native';

import { useStore } from './store';

/**
 * قراءة بيانات الساعة الذكية من Health Connect على أندرويد (نظير HealthKit في iOS).
 *
 * - المكتبة الأصلية تُحمَّل بشكل كسول وعلى أندرويد فقط حتى لا تنهار نسخة الويب/iOS.
 * - القراءة فقط (لا نكتب أي بيانات إلى Health Connect).
 * - «الربط» حالة داخل التطبيق تُحفظ لكل مالك؛ الإلغاء الفعلي للأذونات يتم من إعدادات Health Connect
 *   لأن سحبها برمجياً لا يسري إلا بعد إعادة تشغيل التطبيق.
 */

export type HealthConnectAvailability =
  /** ليس أندرويد. */
  | 'unsupported'
  /** أندرويد لكن Health Connect غير مثبت (ما قبل أندرويد 14 بلا التطبيق). */
  | 'notInstalled'
  /** مثبت لكنه يحتاج تحديثاً من Google Play. */
  | 'updateRequired'
  /** متاح لكن المستخدم لم يربطه بعد. */
  | 'notConnected'
  /** مربوط وجارٍ/تمت القراءة. */
  | 'connected';

export interface Reading {
  value: number;
  /** تاريخ ISO 8601. */
  date: string;
}

export interface RangeReading {
  min: number;
  max: number;
}

export type SleepStageKey = 'deep' | 'light' | 'rem' | 'awake';

export interface SleepSummary {
  /** ساعات النوم الفعلي (بلا الاستيقاظ) لآخر ليلة. */
  asleepHours: number;
  start: string;
  end: string;
  /** دقائق كل مرحلة؛ فارغة إن لم تُرسل الساعة المراحل. */
  stages: Partial<Record<SleepStageKey, number>>;
}

/** لقطة بيانات الساعة، بنفس أسماء HealthSnapshot في iOS تقريباً. */
export interface HealthSnapshot {
  fetchedAt: string;
  heartRate?: Reading;
  heartRateRange?: RangeReading;
  restingHeartRate?: Reading;
  hrv?: Reading;
  bloodOxygen?: Reading;
  bloodOxygenRange?: RangeReading;
  respiratoryRate?: Reading;
  bodyTemperature?: Reading;
  bloodPressure?: { systolic: number; diastolic: number; date: string };
  sleep?: SleepSummary;
  stepsToday?: number;
  mindfulnessMinutesToday?: number;
  mindfulnessSessionsToday?: number;
  glucose?: Reading;
  weight?: Reading;
}

export type HealthRecordType =
  | 'HeartRate'
  | 'RestingHeartRate'
  | 'HeartRateVariabilityRmssd'
  | 'OxygenSaturation'
  | 'RespiratoryRate'
  | 'BodyTemperature'
  | 'BloodPressure'
  | 'SleepSession'
  | 'Steps'
  | 'MindfulnessSession'
  | 'BloodGlucose'
  | 'Weight';

/** أنواع السجلات التي يطلبها التطبيق (قراءة فقط). تطابق أذونات android.permission.health.READ_* في app.json. */
export const requestedRecordTypes: HealthRecordType[] = [
  'HeartRate',
  'RestingHeartRate',
  'HeartRateVariabilityRmssd',
  'OxygenSaturation',
  'RespiratoryRate',
  'BodyTemperature',
  'BloodPressure',
  'SleepSession',
  'Steps',
  'MindfulnessSession',
  'BloodGlucose',
  'Weight',
];

export const recordTypeTitles: Record<HealthRecordType, string> = {
  HeartRate: 'نبض القلب',
  RestingHeartRate: 'نبض الراحة',
  HeartRateVariabilityRmssd: 'تغيّر النبض (HRV)',
  OxygenSaturation: 'أكسجين الدم',
  RespiratoryRate: 'معدل التنفس',
  BodyTemperature: 'درجة الحرارة',
  BloodPressure: 'ضغط الدم',
  SleepSession: 'النوم',
  Steps: 'الخطوات',
  MindfulnessSession: 'الانتباه الذهني',
  BloodGlucose: 'سكر الدم',
  Weight: 'الوزن',
};

// MARK: - تحميل كسول للمكتبة الأصلية

type HealthConnectModule = typeof import('react-native-health-connect');

let cachedModule: HealthConnectModule | null | undefined;

/** يُعيد المكتبة على أندرويد فقط؛ null على المنصات الأخرى أو إن غابت الوحدة الأصلية (Expo Go). */
export function loadHealthConnect(): HealthConnectModule | null {
  if (Platform.OS !== 'android') return null;
  if (cachedModule !== undefined) return cachedModule;
  try {
    // eslint-disable-next-line @typescript-eslint/no-require-imports
    cachedModule = require('react-native-health-connect') as HealthConnectModule;
  } catch {
    cachedModule = null;
  }
  return cachedModule;
}

/** يفحص توفر Health Connect على الجهاز دون طلب أذونات. */
export async function checkAvailability(): Promise<Exclude<HealthConnectAvailability, 'connected'>> {
  const hc = loadHealthConnect();
  if (!hc) return 'unsupported';
  try {
    const status = await hc.getSdkStatus();
    if (status === hc.SdkAvailabilityStatus.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED) return 'updateRequired';
    if (status !== hc.SdkAvailabilityStatus.SDK_AVAILABLE) return 'notInstalled';
    return 'notConnected';
  } catch {
    return 'notInstalled';
  }
}

/** يفتح صفحة Health Connect في Google Play لتثبيته أو تحديثه. */
export function openHealthConnectInStore() {
  Linking.openURL('market://details?id=com.google.android.apps.healthdata&url=healthconnect%3A%2F%2Fonboarding').catch(() =>
    Linking.openURL('https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata')
  );
}

// MARK: - القراءة

const HOUR = 3600 * 1000;

function iso(ms: number) {
  return new Date(ms).toISOString();
}

function startOfToday(now: number) {
  const d = new Date(now);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

function latestBy<T>(items: T[], time: (item: T) => string): T | undefined {
  let best: T | undefined;
  for (const item of items) if (!best || time(item) > time(best)) best = item;
  return best;
}

/**
 * يقرأ آخر القياسات من Health Connect. كل نوع يُقرأ على حدة ويتجاهل فشله (إذن مرفوض مثلاً)
 * حتى لا يمنع قياس واحد ظهور البقية.
 */
export async function readSnapshot(granted: Set<HealthRecordType>, now = Date.now()): Promise<HealthSnapshot> {
  const hc = loadHealthConnect();
  const snapshot: HealthSnapshot = { fetchedAt: iso(now) };
  if (!hc) return snapshot;

  const today = startOfToday(now);
  const last24h = { operator: 'between' as const, startTime: iso(now - 24 * HOUR), endTime: iso(now) };
  const lastWeek = { operator: 'between' as const, startTime: iso(now - 7 * 24 * HOUR), endTime: iso(now) };
  const lastMonth = { operator: 'between' as const, startTime: iso(now - 30 * 24 * HOUR), endTime: iso(now) };
  const todayRange = { operator: 'between' as const, startTime: iso(today), endTime: iso(now) };

  const read = async <T extends HealthRecordType>(type: T, filter: typeof last24h) => {
    if (!granted.has(type)) return [];
    try {
      const result = await hc.readRecords(type, { timeRangeFilter: filter, ascendingOrder: false, pageSize: 500 });
      return result.records;
    } catch (error) {
      console.warn(`Health Connect: تعذر قراءة ${type}`, error);
      return [];
    }
  };

  const [heart, resting, hrv, oxygen, respiratory, temperature, pressure, sleep, mindfulness, glucose, weight] = await Promise.all([
    read('HeartRate', last24h),
    read('RestingHeartRate', lastWeek),
    read('HeartRateVariabilityRmssd', lastWeek),
    read('OxygenSaturation', last24h),
    read('RespiratoryRate', last24h),
    read('BodyTemperature', lastWeek),
    read('BloodPressure', lastMonth),
    read('SleepSession', { operator: 'between', startTime: iso(now - 36 * HOUR), endTime: iso(now) }),
    read('MindfulnessSession', todayRange),
    read('BloodGlucose', lastMonth),
    read('Weight', lastMonth),
  ]);

  // نبض القلب: آخر عيّنة ومدى اليوم.
  const samples = heart.flatMap((r) => r.samples.map((s) => ({ value: s.beatsPerMinute, date: s.time })));
  const latestHeart = latestBy(samples, (s) => s.date);
  if (latestHeart) snapshot.heartRate = latestHeart;
  const todaySamples = samples.filter((s) => new Date(s.date).getTime() >= today);
  if (todaySamples.length > 0) {
    snapshot.heartRateRange = { min: Math.min(...todaySamples.map((s) => s.value)), max: Math.max(...todaySamples.map((s) => s.value)) };
  }

  const latestResting = latestBy(resting, (r) => r.time);
  if (latestResting) snapshot.restingHeartRate = { value: latestResting.beatsPerMinute, date: latestResting.time };

  const latestHRV = latestBy(hrv, (r) => r.time);
  if (latestHRV) snapshot.hrv = { value: latestHRV.heartRateVariabilityMillis, date: latestHRV.time };

  const latestOxygen = latestBy(oxygen, (r) => r.time);
  if (latestOxygen) snapshot.bloodOxygen = { value: latestOxygen.percentage, date: latestOxygen.time };
  const todayOxygen = oxygen.filter((r) => new Date(r.time).getTime() >= today);
  if (todayOxygen.length > 0) {
    snapshot.bloodOxygenRange = { min: Math.min(...todayOxygen.map((r) => r.percentage)), max: Math.max(...todayOxygen.map((r) => r.percentage)) };
  }

  const latestRespiratory = latestBy(respiratory, (r) => r.time);
  if (latestRespiratory) snapshot.respiratoryRate = { value: latestRespiratory.rate, date: latestRespiratory.time };

  const latestTemperature = latestBy(temperature, (r) => r.time);
  if (latestTemperature) snapshot.bodyTemperature = { value: latestTemperature.temperature.inCelsius, date: latestTemperature.time };

  const latestPressure = latestBy(pressure, (r) => r.time);
  if (latestPressure) {
    snapshot.bloodPressure = {
      systolic: latestPressure.systolic.inMillimetersOfMercury,
      diastolic: latestPressure.diastolic.inMillimetersOfMercury,
      date: latestPressure.time,
    };
  }

  // النوم: آخر جلسة انتهت خلال ٣٦ ساعة.
  const lastSleep = latestBy(sleep, (r) => r.endTime);
  if (lastSleep) {
    const stages: Partial<Record<SleepStageKey, number>> = {};
    let asleepMs = 0;
    const stageMap: Record<number, SleepStageKey | null> = {
      [hc.SleepStageType.DEEP]: 'deep',
      [hc.SleepStageType.LIGHT]: 'light',
      [hc.SleepStageType.REM]: 'rem',
      [hc.SleepStageType.AWAKE]: 'awake',
      [hc.SleepStageType.OUT_OF_BED]: 'awake',
      [hc.SleepStageType.SLEEPING]: 'light',
      [hc.SleepStageType.UNKNOWN]: null,
    };
    for (const stage of lastSleep.stages ?? []) {
      const key = stageMap[stage.stage];
      const ms = Math.max(0, new Date(stage.endTime).getTime() - new Date(stage.startTime).getTime());
      if (key) stages[key] = (stages[key] ?? 0) + ms / 60000;
      if (key && key !== 'awake') asleepMs += ms;
      if (key === null) asleepMs += ms;
    }
    const totalMs = Math.max(0, new Date(lastSleep.endTime).getTime() - new Date(lastSleep.startTime).getTime());
    if ((lastSleep.stages ?? []).length === 0) asleepMs = totalMs;
    snapshot.sleep = { asleepHours: asleepMs / HOUR, start: lastSleep.startTime, end: lastSleep.endTime, stages };
  }

  // الخطوات: مجموع اليوم عبر التجميع (يزيل التكرار بين المصادر).
  if (granted.has('Steps')) {
    try {
      const result = await hc.aggregateRecord({ recordType: 'Steps', timeRangeFilter: todayRange });
      snapshot.stepsToday = result.COUNT_TOTAL;
    } catch (error) {
      console.warn('Health Connect: تعذر تجميع الخطوات', error);
    }
  }

  if (mindfulness.length > 0) {
    snapshot.mindfulnessSessionsToday = mindfulness.length;
    snapshot.mindfulnessMinutesToday = mindfulness.reduce((sum, r) => sum + Math.max(0, new Date(r.endTime).getTime() - new Date(r.startTime).getTime()) / 60000, 0);
  }

  const latestGlucose = latestBy(glucose, (r) => r.time);
  if (latestGlucose) snapshot.glucose = { value: latestGlucose.level.inMilligramsPerDeciliter, date: latestGlucose.time };

  const latestWeight = latestBy(weight, (r) => r.time);
  if (latestWeight) snapshot.weight = { value: latestWeight.weight.inKilograms, date: latestWeight.time };

  return snapshot;
}

// MARK: - مخزن مشترك

const connectedKey = (owner: string) => `jorah.healthConnect.connected.${owner}`;
const snapshotKey = (owner: string) => `jorah.healthConnect.snapshot.${owner}`;

interface StoreState {
  owner: string | null;
  availability: HealthConnectAvailability;
  snapshot: HealthSnapshot | null;
  granted: HealthRecordType[];
  isSyncing: boolean;
  error: string | null;
}

/**
 * حالة واحدة لكل التطبيق (لوحة «صحتي» وناشر ملخص الرعاية يقرآن منها معاً) حتى لا تتكرر
 * القراءة من Health Connect عند كل عودة إلى التطبيق.
 */
let state: StoreState = {
  owner: null,
  availability: Platform.OS === 'android' ? 'notConnected' : 'unsupported',
  snapshot: null,
  granted: [],
  isSyncing: false,
  error: null,
};
const listeners = new Set<() => void>();

function setState(patch: Partial<StoreState>) {
  state = { ...state, ...patch };
  listeners.forEach((listener) => listener());
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

async function grantedTypes(): Promise<Set<HealthRecordType>> {
  const hc = loadHealthConnect();
  if (!hc) return new Set();
  const permissions = await hc.getGrantedPermissions();
  const set = new Set<HealthRecordType>();
  for (const p of permissions) {
    if ('recordType' in p && p.accessType === 'read' && (requestedRecordTypes as string[]).includes(p.recordType)) set.add(p.recordType as HealthRecordType);
  }
  return set;
}

/** يقرأ من Health Connect ويحدّث المخزن؛ يُجاهَل إن كانت قراءة جارية. */
async function sync(): Promise<void> {
  const owner = state.owner;
  const hc = loadHealthConnect();
  if (!owner || !hc || state.isSyncing) return;
  setState({ isSyncing: true, error: null });
  try {
    await hc.initialize();
    const set = await grantedTypes();
    if (set.size === 0) {
      setState({ granted: [], availability: 'notConnected' });
      await AsyncStorage.removeItem(connectedKey(owner));
      return;
    }
    const next = await readSnapshot(set);
    if (state.owner !== owner) return;
    setState({ granted: [...set], snapshot: next, availability: 'connected' });
    await AsyncStorage.setItem(snapshotKey(owner), JSON.stringify(next));
  } catch (e) {
    setState({ error: e instanceof Error ? e.message : 'تعذر قراءة بيانات Health Connect' });
  } finally {
    setState({ isSyncing: false });
  }
}

/** التحميل الأولي لمالك جديد: التوفر، حالة الربط المحفوظة، واللقطة المخزّنة، ثم مزامنة إن كان مربوطاً. */
async function activate(owner: string): Promise<void> {
  if (state.owner === owner) return;
  state = { ...state, owner, snapshot: null, granted: [], error: null, isSyncing: false };
  listeners.forEach((l) => l());
  const base = await checkAvailability();
  if (state.owner !== owner) return;
  if (base !== 'notConnected') {
    setState({ availability: base });
    return;
  }
  const [connected, raw] = await Promise.all([AsyncStorage.getItem(connectedKey(owner)), AsyncStorage.getItem(snapshotKey(owner))]);
  if (state.owner !== owner) return;
  let saved: HealthSnapshot | null = null;
  if (raw) {
    try {
      saved = JSON.parse(raw) as HealthSnapshot;
    } catch {
      // لقطة تالفة؛ تُستبدل عند المزامنة.
    }
  }
  if (connected === '1') {
    setState({ snapshot: saved, availability: 'connected' });
    await sync();
  } else {
    setState({ availability: 'notConnected' });
  }
}

async function connect(): Promise<boolean> {
  const hc = loadHealthConnect();
  const owner = state.owner;
  if (!hc || !owner) return false;
  setState({ error: null });
  try {
    const base = await checkAvailability();
    if (base !== 'notConnected') {
      setState({ availability: base });
      return false;
    }
    await hc.initialize();
    await hc.requestPermission(requestedRecordTypes.map((recordType) => ({ accessType: 'read' as const, recordType })));
    const set = await grantedTypes();
    if (set.size === 0) {
      setState({ availability: 'notConnected', error: 'لم يُمنح أي إذن. يمكنك السماح بالقراءة من إعدادات Health Connect.' });
      return false;
    }
    await AsyncStorage.setItem(connectedKey(owner), '1');
    await sync();
    return true;
  } catch (e) {
    setState({ error: e instanceof Error ? e.message : 'تعذر الاتصال بـ Health Connect' });
    return false;
  }
}

async function disconnect(): Promise<void> {
  const owner = state.owner;
  setState({ snapshot: null, granted: [], availability: 'notConnected', error: null });
  if (owner) await Promise.all([AsyncStorage.removeItem(connectedKey(owner)), AsyncStorage.removeItem(snapshotKey(owner))]);
}

if (Platform.OS === 'android') {
  // مزامنة عند العودة إلى التطبيق (الساعة تزامن مع الهاتف في الخلفية).
  AppState.addEventListener('change', (next) => {
    if (next === 'active' && state.availability === 'connected') sync();
  });
}

// MARK: - الخطاف

export interface HealthConnectState {
  availability: HealthConnectAvailability;
  /** آخر لقطة ناجحة (قد تكون محفوظة من جلسة سابقة). */
  snapshot: HealthSnapshot | null;
  /** الأنواع التي منح المستخدم قراءتها. */
  granted: HealthRecordType[];
  isSyncing: boolean;
  error: string | null;
  /** يطلب الأذونات ثم يقرأ البيانات. يُعيد true إن مُنح إذن واحد على الأقل. */
  connect: () => Promise<boolean>;
  /** يعيد القراءة إن كان مربوطاً. */
  refresh: () => Promise<void>;
  /** يفصل الربط داخل التطبيق ويمسح اللقطة؛ الأذونات تبقى حتى يسحبها المستخدم من Health Connect. */
  disconnect: () => Promise<void>;
  /** يفتح إعدادات Health Connect (لإدارة الأذونات) أو المتجر إن لم يكن مثبتاً. */
  openSettings: () => void;
}

/** حالة Health Connect للمالك الحالي: التوفر، الربط، اللقطة الأخيرة، والمزامنة عند العودة للتطبيق. */
export function useHealthConnect(): HealthConnectState {
  const { owner } = useStore();
  const current = useSyncExternalStore(subscribe, () => state, () => state);

  useEffect(() => {
    if (owner && Platform.OS === 'android') activate(owner);
  }, [owner]);

  const openSettings = useCallback(() => {
    const hc = loadHealthConnect();
    if (!hc) return;
    if (current.availability === 'notInstalled' || current.availability === 'updateRequired') openHealthConnectInStore();
    else hc.openHealthConnectSettings();
  }, [current.availability]);

  return useMemo(
    () => ({
      availability: current.availability,
      snapshot: current.owner === owner ? current.snapshot : null,
      granted: current.granted,
      isSyncing: current.isSyncing,
      error: current.error,
      connect,
      refresh: sync,
      disconnect,
      openSettings,
    }),
    [current, owner, openSettings]
  );
}
