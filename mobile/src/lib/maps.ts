import AsyncStorage from '@react-native-async-storage/async-storage';
import Constants from 'expo-constants';
import { Alert, Linking, Platform } from 'react-native';

/**
 * فتح الخرائط والهاتف (Theme/MapsLauncher.swift و Theme/PhoneDialer.swift في iOS).
 *
 * على أندرويد لا توجد خرائط Apple؛ المتاح: خرائط Google وWaze. تُستخدم روابط الويب العامة
 * لأن أندرويد يفتحها في التطبيق المثبت تلقائياً ويتراجع إلى المتصفح إن لم يكن مثبتاً.
 */

// MARK: - الخريطة المدمجة

/**
 * هل يمكن عرض خريطة مدمجة (MapView) على هذا الجهاز؟
 * على أندرويد تحتاج خرائط Google مفتاح `GOOGLE_MAPS_API_KEY` وقت البناء؛ بدونه تنهار مكتبة الخرائط
 * الأصلية في خيط منفصل («API key not found») ولا يلتقطها أي ErrorBoundary، فيُغلق التطبيق كله.
 * لذا لا نعرض MapView أصلاً ونكتفي بالبديل النصي ورابط فتح الخرائط.
 */
export function canShowEmbeddedMap(): boolean {
  // على الويب تعمل الخريطة عبر Google Maps JavaScript API بمفتاح ويب منفصل مقيّد بنطاق الموقع.
  if (Platform.OS === 'web') return Boolean(process.env.EXPO_PUBLIC_GOOGLE_MAPS_WEB_KEY?.trim());
  if (Platform.OS !== 'android') return true;
  const key = Constants.expoConfig?.android?.config?.googleMaps?.apiKey;
  return typeof key === 'string' && key.trim().length > 0;
}

// MARK: - التطبيقات والتفضيل

export type MapsProvider = 'googleMaps' | 'waze' | 'appleMaps';
export type MapsPreference = 'askEveryTime' | MapsProvider;
export type TravelMode = 'driving' | 'walking';

export const providerTitles: Record<MapsProvider, string> = {
  googleMaps: 'خرائط Google',
  waze: 'Waze',
  appleMaps: 'خرائط Apple',
};

export const preferenceTitles: Record<MapsPreference, string> = {
  askEveryTime: 'اسألني كل مرة',
  ...providerTitles,
};

/** التطبيقات المتاحة على هذه المنصة بترتيب العرض. */
export const availableProviders: MapsProvider[] = Platform.OS === 'ios' ? ['appleMaps', 'googleMaps', 'waze'] : ['googleMaps', 'waze'];

const PREFERENCE_KEY = 'jorah.mapsPreference';
let cachedPreference: MapsPreference = 'askEveryTime';

/** يحمّل التفضيل المحفوظ مرة عند بدء التطبيق (يُستدعى تلقائياً عند أول استخدام). */
export async function loadMapsPreference(): Promise<MapsPreference> {
  try {
    const raw = await AsyncStorage.getItem(PREFERENCE_KEY);
    if (raw === 'askEveryTime' || raw === 'googleMaps' || raw === 'waze' || raw === 'appleMaps') cachedPreference = raw;
  } catch {
    // التخزين المحلي غير متاح؛ يبقى الافتراضي.
  }
  return cachedPreference;
}
const preferenceLoaded = loadMapsPreference();

export function getMapsPreference(): MapsPreference {
  return cachedPreference;
}

export async function setMapsPreference(preference: MapsPreference): Promise<void> {
  cachedPreference = preference;
  try {
    await AsyncStorage.setItem(PREFERENCE_KEY, preference);
  } catch {
    // لا شيء؛ يبقى في الذاكرة لهذه الجلسة.
  }
}

/** هل التطبيق مثبت؟ على أندرويد ١١+ قد يعيد false لمخططات غير مُعلنة، فتُستخدم روابط الويب على أي حال. */
export async function isProviderInstalled(provider: MapsProvider): Promise<boolean> {
  const scheme = provider === 'googleMaps' ? 'comgooglemaps://' : provider === 'waze' ? 'waze://' : 'maps://';
  try {
    return await Linking.canOpenURL(scheme);
  } catch {
    return false;
  }
}

// MARK: - الطلب

export type MapsDestination =
  | { kind: 'address'; address: string }
  | { kind: 'coordinate'; latitude: number; longitude: number; label: string };

export type MapsAction = { kind: 'directions'; mode: TravelMode } | { kind: 'show' };

export interface MapsRequest {
  destination: MapsDestination;
  action: MapsAction;
}

export const MapsRequests = {
  /** توجيه إلى عنوان نصي (عيادة، منزل…). */
  directionsToAddress(address: string, mode: TravelMode = 'driving'): MapsRequest {
    return { destination: { kind: 'address', address }, action: { kind: 'directions', mode } };
  },
  /** توجيه إلى إحداثيات محددة (مثل موقع المنزل المحفوظ في النطاق الآمن). */
  directionsTo(latitude: number, longitude: number, label: string, mode: TravelMode = 'driving'): MapsRequest {
    return { destination: { kind: 'coordinate', latitude, longitude, label }, action: { kind: 'directions', mode } };
  },
  showAddress(address: string): MapsRequest {
    return { destination: { kind: 'address', address }, action: { kind: 'show' } };
  },
  show(latitude: number, longitude: number, label: string): MapsRequest {
    return { destination: { kind: 'coordinate', latitude, longitude, label }, action: { kind: 'show' } };
  },
};

export function destinationText(request: MapsRequest): string {
  return request.destination.kind === 'address' ? request.destination.address : request.destination.label;
}

export function actionTitle(request: MapsRequest): string {
  return request.action.kind === 'directions' ? 'بدء التوجيه عبر' : 'عرض الموقع في';
}

// MARK: - بناء الروابط

function encode(text: string): string {
  return encodeURIComponent(text.trim());
}

function encodedDestination(destination: MapsDestination): string | null {
  if (destination.kind === 'address') {
    const trimmed = destination.address.trim();
    return trimmed ? encode(trimmed) : null;
  }
  return `${destination.latitude},${destination.longitude}`;
}

/** الرابط المناسب للطلب في التطبيق المحدد، أو null إن كانت الوجهة فارغة. */
export function mapsURL(request: MapsRequest, provider: MapsProvider): string | null {
  const target = encodedDestination(request.destination);
  if (!target) return null;
  const isCoordinate = request.destination.kind === 'coordinate';
  switch (provider) {
    case 'appleMaps':
      return request.action.kind === 'directions'
        ? `maps://?daddr=${target}&dirflg=${request.action.mode === 'walking' ? 'w' : 'd'}`
        : `maps://?q=${target}`;
    case 'googleMaps':
      return request.action.kind === 'directions'
        ? `https://www.google.com/maps/dir/?api=1&destination=${target}&travelmode=${request.action.mode}`
        : `https://www.google.com/maps/search/?api=1&query=${target}`;
    case 'waze': {
      const query = isCoordinate ? `ll=${target}` : `q=${target}`;
      return request.action.kind === 'directions' ? `https://waze.com/ul?${query}&navigate=yes` : `https://waze.com/ul?${query}`;
    }
  }
}

/** رابط ويب لإحداثيات محددة، صالح للمشاركة في الرسائل لأي جهاز (iPhone أو Android). */
export function shareLink(latitude: number, longitude: number, label: string, provider?: MapsProvider): string {
  const chosen = provider ?? (cachedPreference === 'askEveryTime' ? 'googleMaps' : cachedPreference);
  const coordinates = `${latitude},${longitude}`;
  if (chosen === 'appleMaps') return `https://maps.apple.com/?ll=${coordinates}&q=${encode(label)}`;
  return `https://www.google.com/maps/search/?api=1&query=${coordinates}`;
}

// MARK: - الفتح

/** يفتح الطلب في التطبيق المحدد ويعيد رسالة عربية إن تعذّر، أو null عند النجاح. */
export async function openMaps(request: MapsRequest, provider: MapsProvider): Promise<string | null> {
  const url = mapsURL(request, provider);
  if (!url) return 'تعذّر تجهيز رابط الخريطة لهذا العنوان.';
  try {
    await Linking.openURL(url);
    return null;
  } catch {
    return `تعذّر فتح ${providerTitles[provider]} على هذا الجهاز.`;
  }
}

/**
 * يفتح الخرائط مباشرة إن كان التفضيل ثابتاً، وإلا يعرض نافذة اختيار التطبيق (كما في MapsChooserHost في iOS).
 * يستدعي `onFailure` برسالة عربية إن تعذّر الفتح.
 */
export async function openInMaps(request: MapsRequest, onFailure?: (message: string) => void): Promise<void> {
  await preferenceLoaded;
  const fixed = cachedPreference !== 'askEveryTime' ? cachedPreference : null;
  if (fixed) {
    const error = await openMaps(request, fixed);
    if (error) onFailure?.(error);
    return;
  }
  const installed = await Promise.all(availableProviders.map((provider) => isProviderInstalled(provider)));
  Alert.alert(
    actionTitle(request),
    `${destinationText(request)}\n\nيمكنك تغيير تطبيق الخرائط في أي وقت من الإعدادات.`,
    [
      ...availableProviders.map((provider, index) => ({
        text: installed[index] || provider !== 'waze' ? providerTitles[provider] : `${providerTitles[provider]} (سيُفتح في المتصفح)`,
        onPress: () => {
          openMaps(request, provider).then((error) => {
            if (error) onFailure?.(error);
          });
        },
      })),
      { text: 'إلغاء', style: 'cancel' as const },
    ],
    { cancelable: true }
  );
}

// MARK: - الهاتف (PhoneDialer.swift)

/** يحوّل أي أرقام (عربية أو غربية) إلى أرقام غربية ويُبقي علامة + فقط. */
export function normalizedDigits(phone: string): string {
  let result = '';
  for (const char of phone) {
    const code = char.codePointAt(0) ?? 0;
    if (code >= 0x30 && code <= 0x39) result += char;
    else if (code >= 0x0660 && code <= 0x0669) result += String(code - 0x0660); // الأرقام العربية
    else if (code >= 0x06f0 && code <= 0x06f9) result += String(code - 0x06f0); // الأرقام الفارسية
    else if (char === '+') result += char;
  }
  return result;
}

export function phoneURL(phone: string): string | null {
  const digits = normalizedDigits(phone);
  return digits ? `tel:${digits}` : null;
}

/** رابط فتح تطبيق الرسائل برسالة جاهزة (الصيغة تختلف بين أندرويد وiOS). */
export function smsURL(phone: string, body: string): string | null {
  const digits = normalizedDigits(phone);
  if (!digits) return null;
  const separator = Platform.OS === 'ios' ? '&' : '?';
  return `sms:${digits}${separator}body=${encodeURIComponent(body)}`;
}

/** يحاول الاتصال ويعيد رسالة عربية إن تعذّر، أو null عند النجاح. */
export async function callPhone(phone: string): Promise<string | null> {
  const url = phoneURL(phone);
  if (!url) return 'رقم الجوال غير صالح. عدّل الرقم من الملف الطبي أو شركاء الرعاية.';
  try {
    await Linking.openURL(url);
    return null;
  } catch {
    return `تعذّر فتح تطبيق الهاتف على هذا الجهاز. الرقم: ${normalizedDigits(phone)}`;
  }
}

/** يفتح إعدادات النظام الخاصة بالتطبيق (لتفعيل صلاحية مرفوضة). */
export async function openAppSettings(): Promise<void> {
  try {
    await Linking.openSettings();
  } catch {
    // غير متاح على الويب.
  }
}
