import { TAB_BAR_INSET } from './_layout';
import * as Clipboard from 'expo-clipboard';
import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, Linking, Modal, Platform, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView, useSafeAreaInsets } from 'react-native-safe-area-context';

import { ScreenHeader } from '@/components/ScreenHeader';
import { PillVisual } from '@/components/medications/PillVisual';
import { StockBar } from '@/components/medications/StockBar';
import { confirmFinishCourse, StockChoiceRow } from '@/components/medications/StockChoiceRow';
import { Card, CardHeader, EmptyState, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { courseEndTitle, formatTime, instructionTitles, isCourseFinished, isLowStock, isStoppedByDoctor, medicationOverviews, minutesLabel, toArabicDigits, type MedicationOverview } from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { parseRefillNotice, WASFATY_URL, type RefillNotice } from '@/lib/wasfatySMS';
import { metrics, useColors } from '@/theme';

/** تبويب «الأدوية» (Views/Medications/MedicationsView.swift): ملخص المخزون، رسائل وصفتي، وقائمة الأدوية النشطة. */
export default function Medications() {
  const colors = useColors();
  const { snapshot } = useStore();
  const now = useNow();
  const overviews = useMemo(() => medicationOverviews(snapshot, new Date(now)), [snapshot, now]);
  const lowStockCount = overviews.filter((o) => isLowStock(o.info)).length;
  const finishedCount = overviews.filter((o) => isCourseFinished(o.info)).length;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      <View style={{ paddingHorizontal: metrics.screenMargin, paddingVertical: 12 }}>
        <T weight="bold" size={24}>الأدوية</T>
      </View>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 0, gap: metrics.cardSpacing, paddingBottom: TAB_BAR_INSET + 16 }} showsVerticalScrollIndicator={false}>
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: colors.success, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="medkit" size={24} color="#fff" />
          </View>
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={16}>{toArabicDigits(overviews.length - finishedCount)} أدوية نشطة</T>
            <T size={13} color={lowStockCount === 0 ? colors.textSecondary : colors.alert}>
              {lowStockCount === 0 ? 'المخزون كافٍ لجميع الأدوية.' : `${toArabicDigits(lowStockCount)} بحاجة إلى إعادة تعبئة قريباً.`}
            </T>
            {finishedCount > 0 ? <T size={13} color={colors.textSecondary}>{toArabicDigits(finishedCount)} انتهى علاجها.</T> : null}
          </View>
        </Card>

        <WasfatyRefillCard />

        {overviews.length === 0 ? (
          <Card>
            <EmptyState icon="medkit-outline" title="لا توجد أدوية بعد" detail="اضغط زر (+) في الأسفل لإضافة أول دواء وجدولة جرعاته." />
          </Card>
        ) : (
          <View style={{ gap: 10 }}>
            {overviews.map((overview) => (
              <MedicationOverviewCard key={overview.info.name} overview={overview} />
            ))}
          </View>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

/**
 * بطاقة دواء في القائمة: الحبة، الاسم والجرعة، الأوقات والتكرار، الالتزام، وشريط المخزون.
 * عند انخفاض المخزون تعرض خيارَي «إعادة الصرف» و«انتهى العلاج» تحت الشريط.
 */
function MedicationOverviewCard({ overview }: { overview: MedicationOverview }) {
  const colors = useColors();
  const { refillMedication, finishCourse } = useStore();
  const { info } = overview;
  const finished = isCourseFinished(info);
  const adherence = overview.totalDoses > 0 ? Math.round((overview.takenDoses / overview.totalDoses) * 100) : null;
  return (
    <Pressable
      onPress={() => router.push({ pathname: '/medication/[name]', params: { name: info.name } })}
      accessibilityRole="button"
      accessibilityHint="يفتح تفاصيل الدواء"
      style={({ pressed }) => ({ opacity: pressed ? 0.85 : finished ? 0.7 : 1, transform: [{ scale: pressed ? 0.99 : 1 }] })}
    >
      <Card style={{ padding: 14, gap: 12 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ width: 52, height: 52, borderRadius: 14, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
            <PillVisual shape={info.shape} color={info.color} size={44} />
          </View>
          <View style={{ flex: 1, gap: 3 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <T weight="semibold" size={15} numberOfLines={1} style={{ flexShrink: 1 }}>{info.name}</T>
              {info.isCritical ? <Ionicons name="alert-circle" size={14} color={colors.alert} accessibilityLabel="دواء حرج" /> : null}
              {isLowStock(info) ? (
                <View style={{ paddingHorizontal: 6, paddingVertical: 1, borderRadius: 8, backgroundColor: colors.warning + '24' }}>
                  <T size={10} weight="bold" color={colors.warning}>مخزون منخفض</T>
                </View>
              ) : null}
            </View>
            <T size={12} color={colors.textSecondary} numberOfLines={1}>{info.dosage || instructionTitles[info.instruction]}</T>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
              <Ionicons name="repeat" size={11} color={colors.warning} />
              <T size={11} color={colors.warning} numberOfLines={1}>
                {overview.repeatSummary}
                {overview.dailyMinutes.length ? ` • ${overview.dailyMinutes.slice(0, 3).map(minutesLabel).join('، ')}` : ''}
              </T>
            </View>
          </View>
          <View style={{ alignItems: 'flex-end', gap: 2 }}>
            {overview.nextDose ? (
              <>
                <T size={10} color={colors.textSecondary}>التالية</T>
                <T weight="bold" size={15}>{formatTime(overview.nextDose)}</T>
              </>
            ) : finished ? (
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
                <Ionicons name={isStoppedByDoctor(info) ? 'hand-left-outline' : 'ribbon-outline'} size={12} color={isStoppedByDoctor(info) ? colors.alert : colors.textSecondary} />
                <T size={12} weight="bold" color={isStoppedByDoctor(info) ? colors.alert : colors.textSecondary}>{courseEndTitle(info)}</T>
              </View>
            ) : (
              <T size={12} weight="bold" color={colors.success}>مكتمل</T>
            )}
            {adherence !== null ? (
              <T size={10} color={adherence >= 80 ? colors.success : adherence >= 50 ? colors.warning : colors.alert}>
                الالتزام {toArabicDigits(adherence)}٪
              </T>
            ) : null}
          </View>
        </View>
        <StockBar info={info} />
        {isLowStock(info) ? (
          <StockChoiceRow onRefill={() => refillMedication(info.name)} onFinish={() => confirmFinishCourse(info.name, () => finishCourse(info.name))} />
        ) : null}
      </Card>
    </Pressable>
  );
}

/** بطاقة لصق رسالة «وصفتي» (Views/Medications/WasfatyRefillCard.swift). */
function WasfatyRefillCard() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const [notice, setNotice] = useState<RefillNotice | null>(null);

  const paste = async () => {
    let text = '';
    try {
      text = await Clipboard.getStringAsync();
    } catch {
      text = '';
    }
    const parsed = parseRefillNotice(text);
    if (parsed) {
      setNotice(parsed);
      return;
    }
    const message = 'تأكد أن النص المنسوخ هو رسالة إعادة صرف وصفة من «وصفتي».';
    if (Platform.OS === 'web') window.alert(message);
    else Alert.alert('لم يتم التعرّف على الرسالة', message, [{ text: 'حسناً' }]);
  };

  return (
    <Card>
      <CardHeader title="رسائل وصفتي" icon="mail-unread-outline" tint={colors.appointment} />
      <T size={13} color={colors.textSecondary} style={{ marginBottom: 10 }}>
        وصلتك رسالة إعادة صرف من «وصفتي»؟ انسخها ثم الصقها هنا ليتعرّف عليها جرعة.
      </T>
      <SecondaryButton title="لصق الرسالة" icon="clipboard-outline" color={colors.appointment} onPress={paste} />

      <Modal visible={notice !== null} transparent animationType="fade" onRequestClose={() => setNotice(null)}>
        <View style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.4)', justifyContent: 'center', padding: metrics.screenMargin, direction: 'rtl' }}>
          <View style={{ backgroundColor: colors.background, borderRadius: metrics.cardRadius, overflow: 'hidden', paddingBottom: Math.max(insets.bottom, 8) }}>
            <View style={{ marginTop: -insets.top }}>
              <ScreenHeader title="تذكير وصفتي" backIcon="close" onBack={() => setNotice(null)} />
            </View>
            <View style={{ padding: metrics.screenMargin, gap: 16, alignItems: 'center' }}>
              <Ionicons name="medkit" size={56} color={colors.appointment} />
              <T weight="bold" size={19} center>لديك وصفة تحتاج إعادة صرف</T>
              {notice?.referenceCode ? (
                <T size={13} color={colors.textSecondary} center style={{ direction: 'ltr' }}>
                  الرمز المرجعي: {notice.referenceCode}
                </T>
              ) : null}
              <T size={13} color={colors.textSecondary} center>
                لم تحدّد الرسالة اسم دواء، فلم تُربط بدواء معيّن في جدولك. راجع تطبيق وصفتي لمتابعة الصرف.
              </T>
              <SecondaryButton title="فتح وصفتي" icon="open-outline" onPress={() => Linking.openURL(WASFATY_URL).catch(() => undefined)} style={{ alignSelf: 'stretch' }} />
              <PrimaryButton title="حسناً" icon="checkmark" tint={colors.appointment} height={50} onPress={() => setNotice(null)} style={{ alignSelf: 'stretch' }} />
            </View>
          </View>
        </View>
      </Modal>
    </Card>
  );
}
