import { router } from 'expo-router';
import { Alert, Linking, View } from 'react-native';

import { Card, CardHeader, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { MapsRequests, openInMaps } from '@/lib/maps';
import { formatDistance, useSafeZoneMonitor } from '@/lib/safeZone';
import { useStore } from '@/lib/store';
import { useColors } from '@/theme';

/** يفتح التوجيه مشياً إلى المنزل: مركز النطاق الآمن إن وُجد، وإلا عنوان المنزل من الإعدادات. */
export function openRouteHome(home: { latitude: number; longitude: number } | null, homeAddress: string, onFailure: (message: string) => void) {
  if (home) return openInMaps(MapsRequests.directionsTo(home.latitude, home.longitude, 'المنزل', 'walking'), onFailure);
  if (homeAddress.trim()) return openInMaps(MapsRequests.directionsToAddress(homeAddress, 'walking'), onFailure);
  onFailure('لم يُحدَّد موقع المنزل بعد. أضفه من «النطاق الآمن» أو عنوان المنزل في الإعدادات.');
  return Promise.resolve();
}

/** بطاقة مختصرة للشاشة الرئيسية ووضع ألزهايمر: حالة النطاق، المسافة عن المنزل، وأزرار الموقع والعودة. */
export function SafeZoneStatusCard() {
  const colors = useColors();
  const { settings } = useStore();
  const monitor = useSafeZoneMonitor();
  const { zone, isOutside, isMonitoring, distanceFromHome, pendingAlert } = monitor;
  const fail = (message: string) => Alert.alert('تعذّر فتح الخرائط', message);

  const status = !zone
    ? { text: 'لم يُحدَّد نطاق آمن بعد.', tint: colors.textSecondary, icon: 'shield-outline' as const }
    : !zone.isEnabled || !isMonitoring
      ? { text: 'المراقبة متوقفة.', tint: colors.warning, icon: 'shield-half-outline' as const }
      : isOutside
        ? { text: 'أنت خارج النطاق الآمن.', tint: colors.alert, icon: 'warning' as const }
        : { text: 'أنت داخل النطاق الآمن.', tint: colors.success, icon: 'shield-checkmark' as const };

  return (
    <Card>
      <CardHeader title="النطاق الآمن" icon={status.icon} tint={status.tint} trailing={
        <Ionicons name="settings-outline" size={20} color={colors.textSecondary} onPress={() => router.push('/safe-zone')} accessibilityLabel="إعدادات النطاق الآمن" />
      } />
      <T weight="semibold" color={status.tint}>
        {status.text}
      </T>
      {distanceFromHome !== null ? (
        <T size={13} color={colors.textSecondary}>
          المسافة عن المنزل: {formatDistance(distanceFromHome)}
          {zone ? ` • نصف القطر ${formatDistance(zone.radius)}` : ''}
        </T>
      ) : null}

      {pendingAlert ? (
        <View style={{ marginTop: 12, padding: 12, borderRadius: 14, backgroundColor: colors.alert + '1A', gap: 8 }}>
          <T weight="semibold" size={14} color={colors.alert}>
            خرجت من النطاق الآمن. أرسل موقعك إلى المراقب الصحي.
          </T>
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <PrimaryButton
              title="إرسال رسالة للمراقب"
              icon="chatbubble-ellipses-outline"
              tint={colors.alert}
              height={44}
              style={{ flex: 1 }}
              onPress={() => {
                if (!pendingAlert.smsURL) {
                  Alert.alert('لا يوجد رقم', 'أضف رقم مقدم الرعاية من الملف الطبي أو شركاء الرعاية.');
                  return;
                }
                Linking.openURL(pendingAlert.smsURL)
                  .then(() => monitor.acknowledgeAlert(true))
                  .catch(() => Alert.alert('تعذّر فتح الرسائل', pendingAlert.message));
              }}
            />
            <SecondaryButton title="تجاهل" height={44} onPress={() => monitor.acknowledgeAlert(false)} />
          </View>
        </View>
      ) : null}

      <View style={{ flexDirection: 'row', gap: 8, marginTop: 12 }}>
        {zone ? (
          <PrimaryButton title="طريقي إلى البيت" icon="home" tint={isOutside ? colors.alert : colors.success} height={44} style={{ flex: 1 }} onPress={() => openRouteHome(zone.center, settings.homeAddress, fail)} />
        ) : (
          <PrimaryButton title="إعداد النطاق" icon="shield-checkmark-outline" height={44} style={{ flex: 1 }} onPress={() => router.push('/safe-zone')} />
        )}
        <SecondaryButton title="موقعي الآن" icon="locate-outline" height={44} style={{ flex: 1 }} onPress={() => router.push('/my-location')} />
      </View>
    </Card>
  );
}
