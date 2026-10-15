import * as Location from 'expo-location';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Alert, Pressable, ScrollView, Share, View } from 'react-native';

import { MapOrFallback } from '@/components/safeZone/MapOrFallback';
import { openRouteHome } from '@/components/safeZone/SafeZoneStatusCard';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, SecondaryButton, T, type IconName } from '@/components/ui';
import { getShareStatus, isShareAvailable, publishIfNeeded } from '@/lib/locationShare';
import { MapsRequests, openAppSettings, openInMaps, shareLink } from '@/lib/maps';
import { distanceMeters, type GeoPoint } from '@/lib/model';
import { formatDistance, useSafeZoneMonitor } from '@/lib/safeZone';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** شاشة «موقعي الآن» (MyLocationView.swift): الموقع على الخريطة، العنوان والدقة، المشاركة، والطريق إلى البيت. */
export default function MyLocationScreen() {
  const colors = useColors();
  const { snapshot, account, settings } = useStore();
  const monitor = useSafeZoneMonitor();
  const location = monitor.currentLocation;
  const userName = snapshot.profile?.name || account?.displayName || 'المريض';
  const cloudUID = account?.uid ?? null;

  const [address, setAddress] = useState<string | null>(null);
  const geocodedPoint = useRef<GeoPoint | null>(null);
  const [isSending, setSending] = useState(false);
  const fail = (message: string) => Alert.alert('تعذّر فتح الخرائط', message);

  useEffect(() => {
    monitor.requestAuthorization().then((auth) => {
      // قراءة فورية عند الفتح حتى لا تبقى الشاشة على «جارٍ تحديد موقعك» إن كان الجهاز ثابتاً.
      if (auth === 'always' || auth === 'whenInUse') monitor.refreshLocation();
    });
    monitor.startLocationPreview();
    return () => monitor.stopLocationPreview();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // يُعاد تحويل الإحداثيات إلى عنوان عند التحرك ٣٠ متراً فقط لتوفير الطلبات.
  useEffect(() => {
    if (!location) return;
    if (geocodedPoint.current && distanceMeters(location, geocodedPoint.current) < 30) return;
    geocodedPoint.current = location;
    Location.reverseGeocodeAsync(location)
      .then((results) => {
        const first = results[0];
        if (!first) return;
        const parts = [first.name, first.street, first.district, first.city].filter((part): part is string => Boolean(part && part.trim()));
        const unique = parts.filter((part, index) => parts.indexOf(part) === index);
        setAddress(unique.length ? unique.join('، ') : null);
      })
      .catch(() => undefined);
  }, [location]);

  const shareText = location
    ? ['📍 موقعي الآن', ...(address ? [address] : []), shareLink(location.latitude, location.longitude, `موقع ${userName}`), '— من تطبيق جرعة'].join('\n')
    : '';

  const sendHint = !isShareAvailable
    ? 'الإرسال السحابي غير متاح حالياً على هذا الجهاز.'
    : !cloudUID
      ? 'سجّل الدخول بحساب Google أو Apple أو البريد ليصل موقعك إلى شركائك.'
      : 'يصل موقعك فوراً إلى كل شريك ربط حسابه برمزك، حتى لو كانت المشاركة التلقائية متوقفة.';

  const sendToCaregivers = async (point: GeoPoint) => {
    if (!isShareAvailable) return Alert.alert('معلومة', 'الإرسال السحابي غير مفعّل على هذا الجهاز.');
    if (!cloudUID) return Alert.alert('معلومة', 'سجّل الدخول بحساب سحابي أولاً ليصل موقعك إلى شركاء الرعاية.');
    setSending(true);
    await publishIfNeeded(point, monitor.currentAccuracy ?? 0, monitor.isOutside, cloudUID, userName, true);
    setSending(false);
    const status = getShareStatus();
    Alert.alert('معلومة', status.kind === 'failed' ? `تعذّر الإرسال: ${status.message}` : 'أُرسل موقعك الآن إلى شركاء الرعاية المرتبطين بحسابك.');
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="موقعي الآن" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false}>
        <MapOrFallback height={320} center={location} spanMeters={600} user={location} accuracy={monitor.currentAccuracy} home={monitor.homeLocation} isOutside={monitor.isOutside} />

        {monitor.hasAnyAuthorization ? (
          <>
            <DetailsCard address={address} />

            {location ? (
              <Card>
                <CardHeader title="الإجراءات" icon="share-social-outline" tint={colors.appointment} />
                <PrimaryButton title="فتح في الخرائط" icon="map" tint={colors.appointment} height={48} onPress={() => openInMaps(MapsRequests.show(location.latitude, location.longitude, `موقع ${userName}`), fail)} />
                <SecondaryButton
                  title="مشاركة موقعي"
                  icon="share-outline"
                  style={{ marginTop: 10 }}
                  onPress={() => Share.share({ message: shareText }).catch(() => undefined)}
                />
                <Divider />
                <PrimaryButton
                  title="طريقي إلى البيت"
                  icon="home"
                  tint={monitor.isOutside ? colors.alert : colors.primary}
                  height={48}
                  onPress={() => openRouteHome(monitor.homeLocation, settings.homeAddress, fail)}
                />
                <T size={12} color={colors.textSecondary} style={{ marginTop: 6 }}>
                  {monitor.homeLocation
                    ? `توجيه مشياً إلى مركز النطاق الآمن${monitor.distanceFromHome !== null ? ` (${formatDistance(monitor.distanceFromHome)})` : ''}.`
                    : settings.homeAddress.trim()
                      ? `توجيه إلى عنوان المنزل: ${settings.homeAddress.trim()}`
                      : 'حدد موقع المنزل من «النطاق الآمن» أو عنوان المنزل في الإعدادات.'}
                </T>
                <Divider />
                <PrimaryButton
                  title={isSending ? 'جارٍ الإرسال…' : 'إرسال موقعي لشركاء الرعاية الآن'}
                  icon="radio-outline"
                  height={48}
                  loading={isSending}
                  onPress={() => sendToCaregivers(location)}
                />
                <T size={12} color={colors.textSecondary} style={{ marginTop: 6 }}>
                  {sendHint}
                </T>
              </Card>
            ) : null}
          </>
        ) : (
          <PermissionCard />
        )}
      </ScrollView>
    </View>
  );
}

function relativeTime(date: Date, now: number): string {
  const minutes = Math.round((now - date.getTime()) / 60_000);
  if (minutes < 1) return 'الآن';
  if (minutes < 60) return `قبل ${minutes} دقيقة`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `قبل ${hours} ساعة`;
  return `قبل ${Math.floor(hours / 24)} يوم`;
}

/** بطاقة العنوان والإحداثيات والدقة ووقت آخر تحديد. */
function DetailsCard({ address }: { address: string | null }) {
  const colors = useColors();
  const monitor = useSafeZoneMonitor();
  const now = useNow();
  const { currentLocation: location, currentAccuracy: accuracy, currentLocationDate: date } = monitor;
  const accuracyText = accuracy && accuracy > 0 ? `±${formatDistance(accuracy)}` : 'غير معروفة';
  const coordinatesText = location ? `${location.latitude.toFixed(5)}، ${location.longitude.toFixed(5)}` : '—';

  return (
    <Card>
      <CardHeader title="موقعي" icon="location" tint={colors.success} />
      <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', minHeight: metrics.minTouch }}>
        <Ionicons name="pin-outline" size={18} color={colors.textSecondary} style={{ marginTop: 2 }} />
        <T weight={address ? 'semibold' : 'regular'} color={address ? colors.textPrimary : colors.textSecondary} style={{ flex: 1 }}>
          {address ?? (location ? 'جارٍ تحديد العنوان…' : 'بانتظار تحديد الموقع…')}
        </T>
      </View>
      <Divider />
      <DetailRow icon="globe-outline" title="الإحداثيات" value={coordinatesText} />
      <Divider />
      <DetailRow icon="scan-outline" title="الدقة" value={accuracyText} />
      <Divider />
      <DetailRow icon="time-outline" title="آخر تحديد" value={date ? relativeTime(date, now) : '—'} />
      {monitor.distanceFromHome !== null ? (
        <>
          <Divider />
          <DetailRow icon="home-outline" title="المسافة عن المنزل" value={formatDistance(monitor.distanceFromHome)} />
        </>
      ) : null}

      {monitor.locationErrorMessage ? (
        <>
          <Divider />
          <View style={{ flexDirection: 'row', gap: 8, alignItems: 'flex-start' }}>
            <Ionicons name="warning" size={16} color={colors.alert} style={{ marginTop: 2 }} />
            <T size={12} color={colors.alert} style={{ flex: 1 }}>
              {monitor.locationErrorMessage}
            </T>
          </View>
        </>
      ) : null}

      {monitor.hasReducedAccuracy ? (
        <>
          <Divider />
          <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
            <Ionicons name="locate-outline" size={18} color={colors.warning} style={{ marginTop: 2 }} />
            <View style={{ flex: 1, gap: 4 }}>
              <T size={12} color={colors.textSecondary}>
                الموقع التقريبي مفعّل فقط (دقة بالكيلومترات). النطاق الآمن وإرشاد المنزل يحتاجان الموقع الدقيق.
              </T>
              <Pressable onPress={() => openAppSettings()} style={{ minHeight: 32, justifyContent: 'center' }}>
                <T weight="semibold" size={14} color={colors.tint}>
                  تفعيل الموقع الدقيق
                </T>
              </Pressable>
            </View>
          </View>
        </>
      ) : null}

      <Divider />
      <Pressable
        onPress={() => monitor.refreshLocation()}
        disabled={monitor.isRefreshing}
        style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, minHeight: metrics.minTouch, opacity: monitor.isRefreshing ? 0.6 : 1 }}
      >
        {monitor.isRefreshing ? <ActivityIndicator size="small" color={colors.tint} /> : <Ionicons name="refresh" size={18} color={colors.tint} />}
        <T weight="semibold" size={14} color={colors.tint}>
          {monitor.isRefreshing ? 'جارٍ التحديث…' : 'تحديث موقعي'}
        </T>
      </Pressable>
    </Card>
  );
}

function DetailRow({ icon, title, value }: { icon: IconName; title: string; value: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={18} color={colors.textSecondary} />
      <T style={{ flex: 1 }}>{title}</T>
      <T weight="semibold" size={14} color={colors.textSecondary} numberOfLines={1}>
        {value}
      </T>
    </View>
  );
}

/** بطاقة تطلب صلاحية الموقع أو تشرح كيفية تفعيلها من إعدادات النظام. */
function PermissionCard() {
  const colors = useColors();
  const monitor = useSafeZoneMonitor();
  const isDenied = monitor.authorization === 'denied';
  return (
    <Card>
      <CardHeader title="صلاحية الموقع" icon="locate-outline" tint={isDenied ? colors.alert : colors.warning} />
      <T size={14} color={colors.textSecondary} style={{ marginBottom: 12 }}>
        {isDenied
          ? 'الوصول إلى الموقع مرفوض. فعّله من إعدادات النظام ← جرعة ← الموقع لتحديد موقعك على الخريطة.'
          : 'اسمح لجرعة بالوصول إلى موقعك لتحديده على الخريطة ومشاركته مع شركاء الرعاية.'}
      </T>
      {isDenied ? (
        <PrimaryButton title="فتح إعدادات النظام" icon="settings-outline" tint={colors.alert} height={48} onPress={() => openAppSettings()} />
      ) : (
        <PrimaryButton title="السماح بالوصول إلى الموقع" icon="navigate-outline" tint={colors.tint} height={48} onPress={() => monitor.requestAuthorization()} />
      )}
    </Card>
  );
}
