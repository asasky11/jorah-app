import { useEffect, useRef, useState } from 'react';
import { Alert, Pressable, ScrollView, Switch, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { MapOrFallback } from '@/components/safeZone/MapOrFallback';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Divider, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { MapsRequests, openAppSettings, openInMaps } from '@/lib/maps';
import { SAFE_ZONE_EXIT_MARGIN, type GeoPoint, type ZoneEvent } from '@/lib/model';
import { authorizationText, formatDistance, useSafeZoneMonitor } from '@/lib/safeZone';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

const RADIUS_PRESETS = [100, 200, 500, 1000, 2000];
const RADIUS_MIN = 100;
const RADIUS_MAX = 2000;
const RADIUS_STEP = 50;

/** شاشة النطاق الآمن (SafeZoneSettingsView.swift): المركز على الخريطة، نصف القطر، الصلاحيات، المراقب، والسجل. */
export default function SafeZoneScreen() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { snapshot, setSafeZone } = useStore();
  const monitor = useSafeZoneMonitor();
  const { zone, currentLocation, caregiverPhone } = monitor;

  const [draftCenter, setDraftCenter] = useState<GeoPoint | null>(zone?.center ?? null);
  const [radius, setRadius] = useState(zone?.radius ?? 200);
  const [isEnabled, setEnabled] = useState(zone?.isEnabled ?? false);
  const loaded = useRef(false);

  const caregiver = snapshot.caregivers.find((c) => c.phone.trim() && c.phone.trim() === caregiverPhone) ?? snapshot.caregivers.find((c) => c.phone.trim());
  const caregiverName = caregiver?.name || 'المراقب الصحي';
  // عند توفر الموقع لأول مرة ولم يُحدَّد مركز بعد ولا نطاق محفوظ، يُستخدم تلقائياً ليصبح الحفظ متاحاً.
  const center = draftCenter ?? (zone ? null : currentLocation);
  const canSave = center !== null;

  useEffect(() => {
    if (loaded.current) return;
    loaded.current = true;
    monitor.requestAuthorization();
    monitor.startLocationPreview();
    return () => monitor.stopLocationPreview();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const useCurrentLocation = () => {
    if (!currentLocation) {
      Alert.alert('معلومة', monitor.hasAnyAuthorization ? 'جارٍ تحديد موقعك، حاول بعد لحظات.' : 'اسمح بالوصول إلى الموقع أولاً من بطاقة الصلاحيات.');
      return;
    }
    setDraftCenter(currentLocation);
  };

  const save = () => {
    if (!center) return;
    setSafeZone({ center, radius, isEnabled });
    if (isEnabled && !monitor.hasAlwaysAuthorization) {
      Alert.alert('معلومة', 'حُفظ النطاق. لرصد الخروج والتطبيق مغلق، اختر «السماح طوال الوقت» للموقع من الإعدادات.');
    } else {
      Alert.alert('معلومة', isEnabled ? 'حُفظ النطاق وبدأت المراقبة.' : 'حُفظ النطاق والمراقبة متوقفة.');
    }
  };

  const testAlert = async () => {
    const ok = await monitor.triggerTestAlert();
    Alert.alert('تجربة التنبيه', ok ? 'أُرسل إشعار تجريبي، وستظهر رسالة جاهزة للمراقب في بطاقة النطاق الآمن بالشاشة الرئيسية.' : 'لا يوجد موقع بعد؛ حدد المركز أو انتظر تحديد موقعك.');
  };

  const changeRadius = (delta: number) => setRadius((value) => Math.min(RADIUS_MAX, Math.max(RADIUS_MIN, value + delta)));

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="النطاق الآمن" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 24 }} showsVerticalScrollIndicator={false}>
        <MapOrFallback
          center={center ?? currentLocation}
          spanMeters={radius * 4}
          home={center}
          radius={radius}
          exitRadius={radius + SAFE_ZONE_EXIT_MARGIN}
          isOutside={monitor.isOutside}
          user={currentLocation}
          onPress={setDraftCenter}
          hint={center ? 'اضغط في مكان آخر لتغيير موقع المنزل. الحلقة المتقطعة هي حد الخروج (+٥٠ م).' : 'اضغط على الخريطة لتحديد موقع المنزل، وهو مركز النطاق ووجهة العودة.'}
        />

        <Card>
          <CardHeader title="حدود النطاق" icon="locate" tint={colors.success} />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
            <Ionicons name="resize-outline" size={18} color={colors.textSecondary} />
            <T style={{ flex: 1 }}>نصف القطر</T>
            <T weight="bold" color={colors.success}>
              {formatDistance(radius)}
            </T>
          </View>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginTop: 6 }}>
            <StepButton icon="remove" onPress={() => changeRadius(-RADIUS_STEP)} disabled={radius <= RADIUS_MIN} />
            <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8 }} style={{ flex: 1 }}>
              {RADIUS_PRESETS.map((preset) => (
                <Chip key={preset} title={formatDistance(preset)} selected={radius === preset} onPress={() => setRadius(preset)} />
              ))}
            </ScrollView>
            <StepButton icon="add" onPress={() => changeRadius(RADIUS_STEP)} disabled={radius >= RADIUS_MAX} />
          </View>
          <T size={12} color={colors.textSecondary} style={{ marginTop: 8 }}>
            مثال: ٢٠٠ متر تغطي المنزل والشارع، و١٠٠٠ متر تغطي الحي.
          </T>
          <Divider />
          <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
            <Ionicons name="home" size={18} color={colors.success} style={{ marginTop: 2 }} />
            <T size={12} color={colors.textSecondary} style={{ flex: 1 }}>
              مركز النطاق هو موقع المنزل. عند ابتعاد المريض {SAFE_ZONE_EXIT_MARGIN} متراً خارج الدائرة يُعدّ خارج النطاق، ويوجّهه زر «طريقي إلى البيت» مشياً إلى هذه النقطة بالضبط.
            </T>
          </View>
          <Divider />
          <Pressable onPress={useCurrentLocation} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
            <Ionicons name="navigate" size={18} color={colors.tint} />
            <T weight="semibold" size={14} color={colors.tint} style={{ flex: 1 }}>
              أنا في المنزل الآن: استخدام موقعي كمركز
            </T>
          </Pressable>
          <Divider />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
            <Ionicons name="radio-outline" size={18} color={colors.alert} />
            <T style={{ flex: 1 }}>تفعيل مراقبة الخروج من النطاق</T>
            <Switch value={isEnabled} onValueChange={setEnabled} trackColor={{ true: colors.success }} />
          </View>
        </Card>

        <PermissionCard />

        <Card>
          <CardHeader title="المراقب الصحي" icon="shield-checkmark-outline" tint={colors.appointment} />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
            <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: (caregiverPhone ? colors.success : colors.textSecondary) + '33', alignItems: 'center', justifyContent: 'center' }}>
              <T weight="bold" size={18} color={caregiverPhone ? colors.success : colors.textSecondary}>
                {caregiverName.slice(0, 1)}
              </T>
            </View>
            <View style={{ flex: 1, gap: 2 }}>
              <T weight="semibold" size={14}>
                {caregiverName}
              </T>
              <T size={12} color={caregiverPhone ? colors.textSecondary : colors.alert}>
                {caregiverPhone || 'لا يوجد رقم. أضف رقم مقدم الرعاية من الملف الطبي أو شركاء الرعاية.'}
              </T>
            </View>
          </View>
          <T size={12} color={colors.textSecondary} style={{ marginTop: 6 }}>
            عند الخروج من النطاق: يصل المريض إشعار صاخب، ويُرسل موقعه تلقائياً إلى شركاء الرعاية المرتبطين عبر التطبيق، وتُفتح رسالة جاهزة بموقعه إلى هذا الرقم، ويُسجَّل الحدث هنا.
          </T>
          <SecondaryButton title="تجربة التنبيه" icon="notifications-outline" onPress={testAlert} style={{ marginTop: 12 }} />
        </Card>

        <EventsCard events={monitor.events} onClear={monitor.clearEvents} />
      </ScrollView>

      <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 10, paddingBottom: insets.bottom + 10, gap: 6, borderTopWidth: 1, borderTopColor: colors.separator, backgroundColor: colors.background }}>
        <PrimaryButton title="حفظ النطاق الآمن" icon="shield-checkmark" height={54} disabled={!canSave} onPress={save} />
        {!canSave ? (
          <T size={12} color={colors.warning} center>
            حدد موقع المنزل أولاً: اضغط على الخريطة أو «استخدام موقعي كمركز».
          </T>
        ) : null}
      </View>
    </View>
  );
}

function StepButton({ icon, onPress, disabled }: { icon: 'add' | 'remove'; onPress: () => void; disabled: boolean }) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={icon === 'add' ? 'زيادة نصف القطر' : 'تقليل نصف القطر'}
      disabled={disabled}
      onPress={onPress}
      style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center', opacity: disabled ? 0.4 : 1 }}
    >
      <Ionicons name={icon} size={20} color={colors.textPrimary} />
    </Pressable>
  );
}

/** بطاقة صلاحية الموقع: أندرويد ١٠+ يطلب «أثناء الاستخدام» أولاً ثم «طوال الوقت» من إعدادات النظام. */
function PermissionCard() {
  const colors = useColors();
  const monitor = useSafeZoneMonitor();
  const tint =
    monitor.authorization === 'always' ? colors.success : monitor.authorization === 'whenInUse' ? colors.warning : monitor.authorization === 'denied' ? colors.alert : colors.textSecondary;
  return (
    <Card>
      <CardHeader title="صلاحية الموقع" icon="locate-outline" tint={tint} />
      <T size={14} color={tint} style={{ minHeight: 24 }}>
        {authorizationText(monitor.authorization)}
      </T>
      {monitor.authorization === 'whenInUse' ? (
        <T size={12} color={colors.textSecondary} style={{ marginTop: 4 }}>
          ليعمل الرصد والتطبيق مغلق، اختر «السماح طوال الوقت» في شاشة إعدادات النظام التي ستُفتح.
        </T>
      ) : null}
      {monitor.authorization === 'denied' ? (
        <PrimaryButton title="فتح إعدادات النظام" icon="settings-outline" tint={colors.alert} height={48} style={{ marginTop: 10 }} onPress={() => openAppSettings()} />
      ) : !monitor.hasAlwaysAuthorization ? (
        <PrimaryButton
          title={monitor.hasAnyAuthorization ? 'السماح طوال الوقت' : 'السماح بالوصول إلى الموقع'}
          icon="navigate-outline"
          tint={colors.tint}
          height={48}
          style={{ marginTop: 10 }}
          onPress={() => monitor.requestAuthorization()}
        />
      ) : null}
    </Card>
  );
}

function EventsCard({ events, onClear }: { events: ZoneEvent[]; onClear: () => void }) {
  const colors = useColors();
  const shown = events.slice(0, 10);
  return (
    <Card>
      <CardHeader title="سجل الخروج والعودة" icon="time-outline" tint={colors.warning} />
      {shown.length === 0 ? (
        <T size={12} color={colors.textSecondary} style={{ minHeight: 44 }}>
          لا توجد أحداث بعد. سيظهر هنا كل خروج من النطاق مع الوقت والموقع.
        </T>
      ) : (
        <>
          {shown.map((event, index) => {
            const isExit = event.kind === 'exit';
            return (
              <View key={event.id}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
                  <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: isExit ? colors.alert : colors.success, alignItems: 'center', justifyContent: 'center' }}>
                    <Ionicons name={isExit ? 'walk' : 'home'} size={18} color="#fff" />
                  </View>
                  <View style={{ flex: 1, gap: 2 }}>
                    <T weight="semibold" size={14}>
                      {isExit ? 'خروج من النطاق' : 'عودة إلى النطاق'}
                    </T>
                    <T size={12} color={colors.textSecondary}>
                      {new Date(event.date).toLocaleString('ar', { weekday: 'short', hour: 'numeric', minute: '2-digit' })}
                      {isExit ? ' • ' : ''}
                      {isExit ? (
                        <T size={12} color={event.wasCaregiverNotified ? colors.success : colors.warning}>
                          {event.wasCaregiverNotified ? 'أُبلغ المراقب' : 'لم تُرسل الرسالة'}
                        </T>
                      ) : null}
                    </T>
                  </View>
                  <Pressable
                    accessibilityLabel="فتح الموقع على الخريطة"
                    onPress={() => openInMaps(MapsRequests.show(event.point.latitude, event.point.longitude, 'موقع المريض'), (m) => Alert.alert('تعذّر فتح الخرائط', m))}
                    style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}
                  >
                    <Ionicons name="map-outline" size={20} color={colors.appointment} />
                  </Pressable>
                </View>
                {index < shown.length - 1 ? <Divider /> : null}
              </View>
            );
          })}
          <Pressable
            onPress={() => Alert.alert('مسح السجل؟', 'سيُحذف سجل الخروج والعودة من هذا الجهاز.', [{ text: 'إلغاء', style: 'cancel' }, { text: 'مسح', style: 'destructive', onPress: onClear }])}
            style={{ minHeight: metrics.minTouch, justifyContent: 'center', alignItems: 'center', marginTop: 4 }}
          >
            <T weight="semibold" size={13} color={colors.alert}>
              مسح السجل
            </T>
          </Pressable>
        </>
      )}
    </Card>
  );
}
