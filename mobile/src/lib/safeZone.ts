import AsyncStorage from '@react-native-async-storage/async-storage';
import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Crypto from 'expo-crypto';
import * as Location from 'expo-location';
import * as Notifications from 'expo-notifications';
import * as TaskManager from 'expo-task-manager';
import { useEffect, useSyncExternalStore } from 'react';
import { Platform } from 'react-native';

import { smsURL } from './maps';
import { distanceMeters, isoDate, mapsLink, SAFE_ZONE_EXIT_MARGIN, type GeoPoint, type SafeZone, type ZoneEvent } from './model';
import { useStore } from './store';

/**
 * مراقب النطاق الآمن (Models/SafeZoneMonitor.swift في iOS).
 *
 * في المقدمة تُقارن تحديثات الموقع بنصف القطر مباشرة، وفي الخلفية تعتمد على المراقبة الجغرافية
 * للنظام (expo-location geofencing عبر expo-task-manager) التي توقظ التطبيق عند عبور الحدود.
 * الحالة في مستوى الوحدة (نسخة واحدة) ويقرؤها الواجهة عبر `useSafeZoneMonitor()`.
 */

export const GEOFENCE_TASK = 'jorah.safeZone.geofence';
const GEOFENCE_REGION = 'safeZone';
const EXIT_CHANNEL = 'safeZone';
const EXIT_NOTIFICATION_ID = 'safeZone.exit';
const MAX_EVENTS = 50;
const LAST_OWNER_KEY = 'jorah.safeZone.lastOwner';
const eventsKey = (owner: string) => `jorah.safeZoneEvents.${owner}`;
const outsideKey = (owner: string) => `jorah.safeZoneOutside.${owner}`;

/**
 * الموقع في المقدمة متاح على كل المنصات (على الويب عبر geolocation في المتصفح)؛
 * المراقبة الخلفية والسياج الجغرافي غير متاحين على الويب ولا في Expo Go على أندرويد.
 */
const locationUnavailable = false;
const geofencingUnavailable = Platform.OS === 'web';
const backgroundUnavailable =
  geofencingUnavailable || (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

export type LocationAuthorization = 'notDetermined' | 'denied' | 'whenInUse' | 'always';

/** تنبيه خروج ينتظر الإرسال إلى مقدم الرعاية. */
export interface OutsideAlert {
  id: string;
  point: GeoPoint;
  caregiverPhone: string;
  message: string;
  /** رابط فتح تطبيق الرسائل برسالة جاهزة، أو null إن لم يوجد رقم. */
  smsURL: string | null;
}

export interface SafeZoneState {
  zone: SafeZone | null;
  events: ZoneEvent[];
  currentLocation: GeoPoint | null;
  /** دقة آخر موقع بالأمتار، ووقت استلامه، لعرضهما في شاشة «موقعي الآن». */
  currentAccuracy: number | null;
  currentLocationDate: Date | null;
  isOutside: boolean;
  isMonitoring: boolean;
  authorization: LocationAuthorization;
  /** هل الموقع التقريبي فقط مسموح (أندرويد ١٢+ / iOS ١٤+)؟ */
  hasReducedAccuracy: boolean;
  isRefreshing: boolean;
  locationErrorMessage: string | null;
  /** تنبيه خروج لم يُعالج بعد؛ تلتقطه شاشة المريض لإرسال الرسالة. */
  pendingAlert: OutsideAlert | null;
  caregiverPhone: string;
}

let state: SafeZoneState = {
  zone: null,
  events: [],
  currentLocation: null,
  currentAccuracy: null,
  currentLocationDate: null,
  isOutside: false,
  isMonitoring: false,
  authorization: 'notDetermined',
  hasReducedAccuracy: false,
  isRefreshing: false,
  locationErrorMessage: null,
  pendingAlert: null,
  caregiverPhone: '',
};

const listeners = new Set<() => void>();
function setState(change: Partial<SafeZoneState>) {
  state = { ...state, ...change };
  listeners.forEach((listener) => listener());
}
function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}
export function getSafeZoneState(): SafeZoneState {
  return state;
}

// MARK: - مستهلكو التحديثات (مشاركة الموقع السحابية)

type LocationUpdateHandler = (point: GeoPoint, accuracy: number, isOutside: boolean) => void;
type ZoneEventHandler = (event: ZoneEvent) => void;
let onLocationUpdate: LocationUpdateHandler | null = null;
let onZoneEvent: ZoneEventHandler | null = null;

/** يُستدعى مع كل تحديث موقع (النقطة، الدقة، هل هو خارج النطاق) لمشاركته سحابياً. */
export function setOnLocationUpdate(handler: LocationUpdateHandler | null) {
  onLocationUpdate = handler;
}
/** يُستدعى عند تسجيل حدث خروج أو عودة لنشره فوراً إلى شركاء الرعاية. */
export function setOnZoneEvent(handler: ZoneEventHandler | null) {
  onZoneEvent = handler;
}

// MARK: - الحالة المشتقة

export const hasAnyAuthorization = (auth: LocationAuthorization) => auth === 'whenInUse' || auth === 'always';
export const hasAlwaysAuthorization = (auth: LocationAuthorization) => auth === 'always';

export function exitRadius(zone: SafeZone): number {
  return zone.radius + SAFE_ZONE_EXIT_MARGIN;
}

/** المسافة الحالية بالأمتار بين المريض والمنزل، إن عُرف الموقعان. */
export function distanceFromHome(current: SafeZoneState = state): number | null {
  if (!current.zone || !current.currentLocation) return null;
  return distanceMeters(current.currentLocation, current.zone.center);
}

export function formatDistance(meters: number): string {
  return meters >= 1000 ? `${(meters / 1000).toFixed(1)} كم` : `${Math.round(meters)} م`;
}

export function authorizationText(auth: LocationAuthorization): string {
  switch (auth) {
    case 'always':
      return 'مسموح دائماً، المراقبة تعمل في الخلفية';
    case 'whenInUse':
      return 'مسموح أثناء الاستخدام فقط، اختر «دائماً» للخلفية';
    case 'denied':
      return 'مرفوض، فعّله من إعدادات النظام';
    default:
      return 'لم يُطلب بعد';
  }
}

// MARK: - الصلاحيات

export async function refreshAuthorization(): Promise<LocationAuthorization> {
  if (locationUnavailable) return 'denied';
  try {
    const foreground = await Location.getForegroundPermissionsAsync();
    let authorization: LocationAuthorization;
    if (foreground.status === 'granted') {
      let background = false;
      if (!backgroundUnavailable) {
        try {
          background = (await Location.getBackgroundPermissionsAsync()).granted;
        } catch {
          background = false;
        }
      }
      authorization = background ? 'always' : 'whenInUse';
    } else {
      authorization = foreground.status === 'denied' && !foreground.canAskAgain ? 'denied' : foreground.status === 'denied' ? 'denied' : 'notDetermined';
    }
    setState({ authorization, hasReducedAccuracy: foreground.status === 'granted' && foreground.android?.accuracy === 'coarse' });
    return authorization;
  } catch {
    return state.authorization;
  }
}

/**
 * يطلب الوصول أثناء الاستخدام أولاً، ثم «دائماً» ليعمل الرصد في الخلفية
 * (أندرويد ١٠+ يشترط هذا الترتيب؛ ويفتح إعدادات النظام لخيار «السماح طوال الوقت»).
 */
export async function requestAuthorization(): Promise<LocationAuthorization> {
  if (locationUnavailable) return 'denied';
  try {
    const current = await refreshAuthorization();
    if (current === 'notDetermined' || current === 'denied') {
      await Location.requestForegroundPermissionsAsync();
    } else if (current === 'whenInUse' && !backgroundUnavailable) {
      await Location.requestBackgroundPermissionsAsync();
    }
  } catch {
    // يُعاد تقييم الحالة أدناه على أي حال.
  }
  const authorization = await refreshAuthorization();
  if (hasAnyAuthorization(authorization)) {
    await ensureWatching();
    if (state.zone?.isEnabled) await startMonitoring();
    if (isSharingEnabled) await setLocationSharing(true);
  }
  return authorization;
}

// MARK: - تحديثات الموقع في المقدمة

let subscription: Location.LocationSubscription | null = null;
let previewCount = 0;
let isSharingEnabled = false;

function shouldWatch(): boolean {
  return previewCount > 0 || state.isMonitoring || isSharingEnabled;
}

async function ensureWatching() {
  if (locationUnavailable || subscription || !shouldWatch() || !hasAnyAuthorization(state.authorization)) return;
  try {
    subscription = await Location.watchPositionAsync(
      { accuracy: Location.LocationAccuracy.High, distanceInterval: 10, timeInterval: 15_000 },
      handleLocation,
      (error) => handleLocationError(String(error))
    );
  } catch (error) {
    handleLocationError((error as Error).message);
  }
}

function stopWatchingIfIdle() {
  if (shouldWatch() || !subscription) return;
  subscription.remove();
  subscription = null;
}

/** تحديثات الموقع في المقدمة لعرض موقع المستخدم على الخريطة وتحديد المركز. */
export async function startLocationPreview() {
  previewCount += 1;
  await ensureWatching();
}

/** يوقف تحديثات المعاينة عند مغادرة الشاشة، ما لم تكن مراقبة النطاق نشطة. */
export function stopLocationPreview() {
  previewCount = Math.max(0, previewCount - 1);
  stopWatchingIfIdle();
}

let refreshTimeout: ReturnType<typeof setTimeout> | null = null;
let refreshStartedAt = 0;

/** إعادة تحديد الموقع فوراً (زر «تحديث موقعي»): يطلب قراءة جديدة واحدة. */
export async function refreshLocation() {
  if (!hasAnyAuthorization(state.authorization)) {
    if (state.authorization === 'notDetermined') {
      setState({ locationErrorMessage: null });
      await requestAuthorization();
    } else {
      setState({ locationErrorMessage: 'الوصول إلى الموقع مرفوض. فعّله من إعدادات النظام ← جرعة ← الموقع.' });
    }
    return;
  }
  setState({ isRefreshing: true, locationErrorMessage: null });
  refreshStartedAt = Date.now();
  if (refreshTimeout) clearTimeout(refreshTimeout);
  refreshTimeout = setTimeout(() => {
    if (!state.isRefreshing) return;
    setState({ isRefreshing: false, locationErrorMessage: 'لم تصل قراءة جديدة. تأكد من تفعيل خدمات الموقع، وجرّب في مكان مكشوف أو قرب نافذة.' });
  }, 15_000);
  try {
    const services = await Location.hasServicesEnabledAsync();
    if (!services) {
      handleLocationError('الوصول إلى الموقع مرفوض أو خدمات الموقع متوقفة. فعّلها من إعدادات النظام.');
      return;
    }
    const location = await Location.getCurrentPositionAsync({ accuracy: Location.LocationAccuracy.High });
    handleLocation(location);
  } catch (error) {
    handleLocationError((error as Error).message);
  }
  await ensureWatching();
}

/** يُبقي مؤشر «جارٍ التحديث» ظاهراً لحظة على الأقل حتى يلمس المستخدم أن الضغطة أثمرت. */
function finishRefreshing() {
  if (!state.isRefreshing) return;
  if (refreshTimeout) clearTimeout(refreshTimeout);
  const remaining = Math.max(0, 800 - (Date.now() - refreshStartedAt));
  if (remaining === 0) setState({ isRefreshing: false });
  else setTimeout(() => setState({ isRefreshing: false }), remaining);
}

function handleLocation(location: Location.LocationObject) {
  const point: GeoPoint = { latitude: location.coords.latitude, longitude: location.coords.longitude };
  const accuracy = Math.max(location.coords.accuracy ?? 0, 0);
  // وقت الاستلام لا وقت القراءة: الجهاز الثابت يعيد القراءة المخزّنة بطابعها القديم.
  setState({ currentLocation: point, currentAccuracy: accuracy, currentLocationDate: new Date(), locationErrorMessage: null });
  finishRefreshing();
  evaluate(point);
  if (isSharingEnabled) onLocationUpdate?.(point, accuracy, state.isOutside);
}

/** أخطاء الموقع العابرة لا توقف المراقبة، لكنها تُعرض للمستخدم بدل الانتظار الصامت. */
function handleLocationError(message: string) {
  const lower = message.toLowerCase();
  let text: string | null;
  if (lower.includes('denied') || lower.includes('مرفوض')) text = 'الوصول إلى الموقع مرفوض أو خدمات الموقع متوقفة. فعّلها من إعدادات النظام.';
  else if (lower.includes('network')) text = 'لا يوجد اتصال كافٍ لتحديد الموقع. حاول مجدداً عند توفر الشبكة.';
  else if (lower.includes('unavailable') || lower.includes('timeout')) text = state.isRefreshing ? 'تعذّر تحديد الموقع حالياً. اخرج إلى مكان مكشوف وأعد المحاولة.' : state.locationErrorMessage;
  else text = state.isRefreshing ? `تعذّر تحديد الموقع: ${message}` : state.locationErrorMessage;
  if (refreshTimeout) clearTimeout(refreshTimeout);
  setState({ isRefreshing: false, locationErrorMessage: text });
}

/** مشاركة الموقع مع شركاء الرعاية: تُبقي التحديثات تعمل حتى عندما لا تكون مراقبة النطاق نشطة. */
export async function setLocationSharing(enabled: boolean) {
  isSharingEnabled = enabled;
  if (!enabled) {
    stopWatchingIfIdle();
    return;
  }
  if (!hasAnyAuthorization(state.authorization)) {
    if (state.authorization === 'notDetermined') await requestAuthorization();
    return;
  }
  await ensureWatching();
  // دفعة أولى فورية حتى لا ينتظر الشريك أول تحرك ملحوظ.
  if (!state.currentLocation) {
    try {
      const last = await Location.getLastKnownPositionAsync();
      if (last) handleLocation(last);
    } catch {
      // لا شيء.
    }
  }
}

// MARK: - المالك والنطاق

let currentOwner: string | null = null;

/** يربط السجل المحلي بالمالك الحالي (uid أو guest) ويحمّل أحداثه. */
export async function setOwner(owner: string | null) {
  if (owner === currentOwner) return;
  currentOwner = owner;
  if (!owner) {
    setState({ events: [], isOutside: false, pendingAlert: null });
    return;
  }
  try {
    await AsyncStorage.setItem(LAST_OWNER_KEY, owner);
    const [savedEvents, savedOutside] = await Promise.all([AsyncStorage.getItem(eventsKey(owner)), AsyncStorage.getItem(outsideKey(owner))]);
    if (currentOwner !== owner) return;
    setState({ events: savedEvents ? (JSON.parse(savedEvents) as ZoneEvent[]) : [], isOutside: savedOutside === '1' });
  } catch {
    setState({ events: [] });
  }
}

export function setCaregiverPhone(phone: string) {
  if (phone !== state.caregiverPhone) setState({ caregiverPhone: phone });
}

function sameZone(a: SafeZone | null, b: SafeZone | null): boolean {
  if (!a || !b) return a === b;
  return a.radius === b.radius && a.isEnabled === b.isEnabled && a.center.latitude === b.center.latitude && a.center.longitude === b.center.longitude;
}

/** يطبّق النطاق المحفوظ في اللقطة (المصدر الوحيد للحقيقة هو المتجر) ويبدأ المراقبة أو يوقفها. */
export async function applyZone(zone: SafeZone | null) {
  if (sameZone(zone, state.zone) && state.isMonitoring === Boolean(zone?.isEnabled && hasAnyAuthorization(state.authorization))) return;
  setState({ zone });
  if (zone?.isEnabled) await startMonitoring();
  else await stopMonitoring();
}

// MARK: - المراقبة

let registeredZone: SafeZone | null = null;

export async function startMonitoring() {
  const zone = state.zone;
  if (!zone?.isEnabled || !hasAnyAuthorization(state.authorization)) return;
  setState({ isMonitoring: true });
  await ensureWatching();
  if (state.currentLocation) evaluate(state.currentLocation);
  await syncGeofence(zone);
}

export async function stopMonitoring() {
  setState({ isMonitoring: false, isOutside: false });
  if (currentOwner) AsyncStorage.removeItem(outsideKey(currentOwner)).catch(() => undefined);
  stopWatchingIfIdle();
  registeredZone = null;
  if (backgroundUnavailable) return;
  try {
    if (await Location.hasStartedGeofencingAsync(GEOFENCE_TASK)) await Location.stopGeofencingAsync(GEOFENCE_TASK);
  } catch {
    // لم تكن مسجّلة.
  }
}

/** المراقبة الجغرافية للنظام: توقظ التطبيق في الخلفية عند عبور حدود النطاق (حد الخروج = نصف القطر + ٥٠ م). */
async function syncGeofence(zone: SafeZone) {
  if (backgroundUnavailable || !hasAlwaysAuthorization(state.authorization)) return;
  if (registeredZone && sameZone(registeredZone, zone)) return;
  registeredZone = zone;
  try {
    await Location.startGeofencingAsync(GEOFENCE_TASK, [
      {
        identifier: GEOFENCE_REGION,
        latitude: zone.center.latitude,
        longitude: zone.center.longitude,
        radius: exitRadius(zone),
        notifyOnEnter: true,
        notifyOnExit: true,
      },
    ]);
  } catch (error) {
    registeredZone = null;
    console.warn('تعذر تسجيل المراقبة الجغرافية:', error);
  }
}

// MARK: - التقييم

function evaluate(point: GeoPoint) {
  const zone = state.zone;
  if (!zone?.isEnabled || !state.isMonitoring) return;
  const distance = distanceMeters(point, zone.center);
  // يُحتسب الخروج عند تجاوز الدائرة بخمسين متراً، وتُحتسب العودة عند دخول الدائرة نفسها.
  const outside = state.isOutside ? distance > zone.radius : distance > exitRadius(zone);
  updateOutside(outside, point);
}

function makeAlert(id: string, point: GeoPoint, caregiverPhone: string): OutsideAlert {
  const message = `⚠️ تنبيه من تطبيق جرعة: خرج المريض من النطاق الآمن. موقعه الحالي: ${mapsLink(point)}`;
  return { id, point, caregiverPhone, message, smsURL: smsURL(caregiverPhone, message) };
}

function updateOutside(outside: boolean, point: GeoPoint | null) {
  if (outside === state.isOutside) return;
  setState({ isOutside: outside });
  if (currentOwner) AsyncStorage.setItem(outsideKey(currentOwner), outside ? '1' : '0').catch(() => undefined);
  if (!point) return;
  const event: ZoneEvent = { id: Crypto.randomUUID(), date: isoDate(new Date()), kind: outside ? 'exit' : 'returned', point, wasCaregiverNotified: false };
  const events = [event, ...state.events].slice(0, MAX_EVENTS);
  setState({ events, ...(outside ? { pendingAlert: makeAlert(event.id, point, state.caregiverPhone) } : null) });
  persistEvents(events);
  onZoneEvent?.(event);
  if (outside) scheduleExitNotification();
}

export function acknowledgeAlert(sent: boolean) {
  let events = state.events;
  if (sent) {
    const index = events.findIndex((event) => event.kind === 'exit' && !event.wasCaregiverNotified);
    if (index >= 0) {
      events = events.map((event, i) => (i === index ? { ...event, wasCaregiverNotified: true } : event));
      persistEvents(events);
    }
  }
  setState({ events, pendingAlert: null });
}

export function clearEvents() {
  setState({ events: [] });
  persistEvents([]);
}

/** تجربة التنبيه: تنبيه خروج صوري بالموقع الحالي دون تسجيله في السجل. */
export async function triggerTestAlert() {
  const point = state.currentLocation ?? state.zone?.center ?? null;
  if (!point) return false;
  setState({ pendingAlert: makeAlert(Crypto.randomUUID(), point, state.caregiverPhone) });
  await scheduleExitNotification();
  return true;
}

function persistEvents(events: ZoneEvent[]) {
  if (!currentOwner) return;
  AsyncStorage.setItem(eventsKey(currentOwner), JSON.stringify(events)).catch(() => undefined);
}

// MARK: - الإشعار المحلي

const notificationsUnavailable =
  Platform.OS === 'web' || (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

/** إشعار محلي صاخب على هاتف المريض عند الخروج من النطاق. */
async function scheduleExitNotification() {
  if (notificationsUnavailable) return;
  try {
    if (Platform.OS === 'android') {
      await Notifications.setNotificationChannelAsync(EXIT_CHANNEL, {
        name: 'النطاق الآمن',
        importance: Notifications.AndroidImportance.MAX,
        vibrationPattern: [0, 400, 200, 400],
        lightColor: '#D9534F',
      });
    }
    let permission = await Notifications.getPermissionsAsync();
    if (!permission.granted) permission = await Notifications.requestPermissionsAsync();
    if (!permission.granted) return;
    await Notifications.scheduleNotificationAsync({
      identifier: EXIT_NOTIFICATION_ID,
      content: {
        title: 'أنت خارج النطاق الآمن',
        body: 'افتح جرعة واضغط «طريقي إلى البيت» ليرشدك إلى المنزل. سيصل موقعك إلى مقدم الرعاية.',
        sound: true,
        priority: Notifications.AndroidNotificationPriority.MAX,
        data: { kind: 'safeZone.exit' },
      },
      trigger: { type: Notifications.SchedulableTriggerInputTypes.TIME_INTERVAL, seconds: 1, channelId: EXIT_CHANNEL },
    });
  } catch (error) {
    console.warn('تعذر إشعار الخروج من النطاق:', error);
  }
}

// MARK: - مهمة الخلفية (تُعرَّف في مستوى الوحدة لتُسجَّل عند بدء التطبيق)

interface GeofenceTaskData {
  eventType: Location.LocationGeofencingEventType;
  region: Location.LocationRegion;
}

/** يعالج حدث المراقبة الجغرافية؛ قد يعمل والتطبيق مغلق فتكون حالة الوحدة فارغة ويُستعاد المالك من القرص. */
export async function handleGeofenceEvent(eventType: Location.LocationGeofencingEventType, region: Location.LocationRegion) {
  if (region.identifier && region.identifier !== GEOFENCE_REGION) return;
  if (!currentOwner) {
    const saved = await AsyncStorage.getItem(LAST_OWNER_KEY).catch(() => null);
    if (saved) await setOwner(saved);
  }
  let point = state.currentLocation;
  if (!point) {
    try {
      const last = await Location.getLastKnownPositionAsync();
      if (last) point = { latitude: last.coords.latitude, longitude: last.coords.longitude };
    } catch {
      point = null;
    }
  }
  if (!point && eventType === Location.LocationGeofencingEventType.Exit) point = { latitude: region.latitude, longitude: region.longitude };
  updateOutside(eventType === Location.LocationGeofencingEventType.Exit, point);
}

if (!geofencingUnavailable) {
  try {
    TaskManager.defineTask<GeofenceTaskData>(GEOFENCE_TASK, async ({ data, error }) => {
      if (error || !data) return;
      await handleGeofenceEvent(data.eventType, data.region);
    });
  } catch (error) {
    console.warn('تعذر تعريف مهمة المراقبة الجغرافية:', error);
  }
}

// MARK: - الخطاف

let authorizationLoaded = false;

/**
 * يقرأ حالة المراقب ويربطه بالمتجر: النطاق من `snapshot.safeZone`، ورقم المراقب من الملف الطبي
 * (أو أول شريك رعاية برقم)، والسجل المحلي بالمالك الحالي.
 */
export function useSafeZoneMonitor() {
  const current = useSyncExternalStore(subscribe, getSafeZoneState, getSafeZoneState);
  const { snapshot, owner } = useStore();
  const zone = snapshot.safeZone ?? null;
  const caregiverPhone = snapshot.profile?.caregiverPhone?.trim() || snapshot.caregivers.find((caregiver) => caregiver.phone.trim())?.phone.trim() || '';

  useEffect(() => {
    if (authorizationLoaded) return;
    authorizationLoaded = true;
    refreshAuthorization();
  }, []);
  useEffect(() => {
    setOwner(owner);
  }, [owner]);
  useEffect(() => {
    setCaregiverPhone(caregiverPhone);
  }, [caregiverPhone]);
  useEffect(() => {
    applyZone(zone);
  }, [zone, current.authorization]);

  return {
    ...current,
    hasAnyAuthorization: hasAnyAuthorization(current.authorization),
    hasAlwaysAuthorization: hasAlwaysAuthorization(current.authorization),
    homeLocation: current.zone?.center ?? null,
    distanceFromHome: distanceFromHome(current),
    requestAuthorization,
    startLocationPreview,
    stopLocationPreview,
    refreshLocation,
    acknowledgeAlert,
    clearEvents,
    triggerTestAlert,
  };
}
