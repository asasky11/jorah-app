import { router } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { Alert, Pressable, ScrollView, View } from 'react-native';

import { PatientCareStatusCard } from '@/components/caregivers/PatientCareStatusCard';
import { PatientMap } from '@/components/caregivers/PatientMap';
import { StatusBanner } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, SecondaryButton, T, type IconName } from '@/components/ui';
import { ageText, isCareShareAvailable, isLocationStale, postLocalNotification, subscribeAlerts, subscribeLocation, subscribeSharingStatus, type LocationAlert, type SharedLocation } from '@/lib/careShare';
import { MapsRequests, callPhone, openInMaps } from '@/lib/maps';
import { usePatientLink } from '@/lib/patientLink';
import { useNow } from '@/lib/useNow';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * شاشة شريك الرعاية (PatientLocationView.swift): موقع المريض الحي على الخريطة، حالته داخل أو خارج النطاق،
 * متابعة علاجه، الاتصال به أو التوجيه إليه، آخر تنبيهات الخروج والعودة، وإلغاء الربط.
 */
export default function PatientLocationScreen() {
  const colors = useColors();
  const { patient, unlink, isLoaded } = usePatientLink();
  const { snapshot } = useStore();
  const now = useNow(60_000);
  const [location, setLocation] = useState<SharedLocation | null>(null);
  const [isSharingPaused, setSharingPaused] = useState(false);
  const [alerts, setAlerts] = useState<LocationAlert[]>([]);
  const knownAlertIDs = useRef<Set<string> | null>(null);
  const uid = patient?.uid;

  useEffect(() => {
    if (!uid) return;
    knownAlertIDs.current = null;
    const unsubscribers = [
      subscribeLocation(uid, setLocation),
      subscribeSharingStatus(uid, (isSharing) => setSharingPaused(isSharing === false)),
      subscribeAlerts(uid, (update) => {
        const ids = new Set(update.map((a) => a.id));
        const known = knownAlertIDs.current;
        knownAlertIDs.current = ids;
        if (known) {
          const newExit = update.find((a) => a.kind === 'exit' && !known.has(a.id));
          if (newExit) postLocalNotification(`patientExit.${newExit.id}`, `خرج ${newExit.patientName} من النطاق الآمن`, 'افتح جرعة لمتابعة موقعه الحالي والتوجيه إليه.');
        }
        setAlerts(update);
      }),
    ];
    return () => unsubscribers.forEach((fn) => fn());
  }, [uid]);

  useEffect(() => {
    if (isLoaded && !patient) router.replace('/caregivers');
  }, [isLoaded, patient]);

  if (!patient) return <View style={{ flex: 1, backgroundColor: colors.background }} />;

  // رقم المريض للاتصال: من شريك محفوظ محلياً بنفس الاسم إن وُجد (الملخص المشترك لا يحمل رقماً).
  const phone = snapshot.caregivers.find((c) => c.name.trim() === patient.name.trim())?.phone ?? '';
  const label = `موقع ${patient.name}`;

  const confirmUnlink = () =>
    Alert.alert('إلغاء الربط؟', `لن تصلك تحديثات موقع ${patient.name} بعد الآن. يمكنك الربط مجدداً برمز جديد.`, [
      { text: 'تراجع', style: 'cancel' },
      {
        text: 'إلغاء الربط',
        style: 'destructive',
        onPress: () => {
          unlink();
          router.back();
        },
      },
    ]);

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title={label} />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }}>
        <PatientMap location={location} isSharingPaused={isSharingPaused} patientName={patient.name} />

        <Card>
          <StatusBanner {...statusFor(patient.name, location, isSharingPaused, now, colors)} />
        </Card>

        <PatientCareStatusCard patient={patient} />

        {location && (
          <Card>
            <CardHeader title="الوصول إليه" icon="location" tint={colors.appointment} />
            <View style={{ gap: 10 }}>
              <View style={{ flexDirection: 'row', gap: 10 }}>
                <PrimaryButton
                  title="الاتجاهات"
                  icon="car"
                  tint={colors.appointment}
                  height={48}
                  style={{ flex: 1 }}
                  onPress={() => openInMaps(MapsRequests.directionsTo(location.point.latitude, location.point.longitude, label), (message) => Alert.alert('تعذّر فتح الخرائط', message))}
                />
                <PrimaryButton
                  title="اتصال"
                  icon="call"
                  height={48}
                  style={{ flex: 1 }}
                  onPress={async () => {
                    if (!phone) {
                      Alert.alert('لا يوجد رقم', `أضف ${patient.name} في «شركاء الرعاية» برقم جواله ليظهر هنا زر الاتصال.`);
                      return;
                    }
                    const failure = await callPhone(phone);
                    if (failure) Alert.alert('تعذّر الاتصال', failure);
                  }}
                />
              </View>
              <SecondaryButton title="عرض الموقع في الخرائط" icon="map-outline" color={colors.tint} onPress={() => openInMaps(MapsRequests.show(location.point.latitude, location.point.longitude, label))} />
            </View>
          </Card>
        )}

        <Card>
          <CardHeader title="تنبيهات الخروج والعودة" icon="notifications-outline" tint={colors.warning} />
          {alerts.length === 0 ? (
            <T size={13} color={colors.textSecondary} style={{ minHeight: 44 }}>
              لا توجد تنبيهات بعد. سيظهر هنا كل خروج من النطاق الآمن فور حدوثه.
            </T>
          ) : (
            alerts.map((alert, index) => (
              <View key={alert.id}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
                  <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: alert.kind === 'exit' ? colors.alert : colors.success, alignItems: 'center', justifyContent: 'center' }}>
                    <Ionicons name={alert.kind === 'exit' ? 'exit-outline' : 'enter-outline'} size={18} color="#fff" />
                  </View>
                  <View style={{ flex: 1, gap: 2 }}>
                    <T weight="semibold" size={14}>
                      {alert.kind === 'exit' ? 'خروج من النطاق' : 'عودة إلى النطاق'}
                    </T>
                    <T size={12} color={colors.textSecondary}>
                      {new Date(alert.date).toLocaleString('ar', { weekday: 'short', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' })}
                    </T>
                  </View>
                  <Pressable accessibilityLabel="فتح الموقع على الخريطة" onPress={() => openInMaps(MapsRequests.show(alert.point.latitude, alert.point.longitude, `موقع ${alert.patientName}`))} style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
                    <Ionicons name="map-outline" size={22} color={colors.appointment} />
                  </Pressable>
                </View>
                {index < alerts.length - 1 && <Divider />}
              </View>
            ))
          )}
        </Card>

        <Pressable accessibilityRole="button" onPress={confirmUnlink} style={{ height: 52, borderRadius: metrics.innerRadius, backgroundColor: colors.card, borderWidth: 1, borderColor: colors.cardBorder, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8 }}>
          <Ionicons name="person-remove-outline" size={18} color={colors.alert} />
          <T weight="bold" size={15} color={colors.alert}>
            إلغاء الربط بهذا المريض
          </T>
        </Pressable>
      </ScrollView>
    </View>
  );
}

function statusFor(patientName: string, location: SharedLocation | null, isSharingPaused: boolean, now: number, colors: ReturnType<typeof useColors>): { icon: IconName; title: string; detail: string; tint: string } {
  if (!isCareShareAvailable) return { icon: 'cloud-offline-outline', title: 'المشاركة السحابية غير مفعّلة', detail: 'غير متاحة حالياً على هذا الجهاز.', tint: colors.warning };
  if (isSharingPaused) return { icon: 'location-outline', title: 'المشاركة متوقفة', detail: `أوقف ${patientName} مشاركة موقعه من هاتفه. سيظهر موقعه هنا تلقائياً عند إعادة تفعيلها.`, tint: colors.textSecondary };
  if (!location) return { icon: 'location-outline', title: 'لم يصل موقع بعد', detail: `تأكد أن ${patientName} سجّل الدخول بحسابه، وأن مشاركة الموقع مفعّلة لديه، وأنه سمح بالوصول إلى الموقع.`, tint: colors.textSecondary };
  if (location.isOutsideSafeZone) return { icon: 'warning', title: 'خارج النطاق الآمن', detail: `آخر تحديث ${ageText(location.updatedAt, now)}.`, tint: colors.alert };
  if (isLocationStale(location, now)) return { icon: 'time-outline', title: 'آخر موقع معروف', detail: `لم يصل تحديث منذ ${ageText(location.updatedAt, now)}. قد يكون الهاتف مغلقاً أو بلا اتصال.`, tint: colors.warning };
  return { icon: 'shield-checkmark', title: 'في الموقع المعتاد', detail: `آخر تحديث ${ageText(location.updatedAt, now)}.`, tint: colors.success };
}
