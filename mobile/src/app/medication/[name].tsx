import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, Modal, Platform, Pressable, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { ScreenHeader } from '@/components/ScreenHeader';
import { ClinicalProfileCard, FormRow } from '@/components/medications/ClinicalProfileCard';
import { PillVisual } from '@/components/medications/PillVisual';
import { StockBar } from '@/components/medications/StockBar';
import { confirmFinishCourse } from '@/components/medications/StockChoiceRow';
import { Card, CardHeader, Divider, EmptyState, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import {
  adherenceHistory,
  dosesOf,
  formatDate,
  formatTime,
  instructionTitles,
  isDoseActionable,
  isCourseFinished,
  courseEndTitle,
  doseStatusTitle,
  isStoppedByDoctor,
  isLowStock,
  minutesLabel,
  toArabicDigits,
  type DayAdherence,
  type DoseStatus,
  type SkipReason,
  type MedicationInfo,
  type ReminderItem,
} from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

const instructionIcons: Record<MedicationInfo['instruction'], IconName> = {
  none: 'water-outline',
  withFood: 'restaurant-outline',
  beforeFood: 'time-outline',
  emptyStomach: 'sunny-outline',
  beforeSleep: 'moon-outline',
};

/** شاشة تفاصيل الدواء (Views/Medications/MedicationDetailsView.swift). */
export default function MedicationDetails() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { name } = useLocalSearchParams<{ name: string }>();
  const { snapshot, removeMedicationCompletely, refillMedication, finishCourse, resumeCourse, updateMedication, shiftUpcomingDoses, markTaken, snooze, skip } = useStore();
  const now = useNow();
  const info = snapshot.medications.find((m) => m.name === name) ?? null;
  const doses = useMemo(() => (name ? dosesOf(snapshot.items, name) : []), [snapshot.items, name]);
  const history = useMemo(() => (name ? adherenceHistory(snapshot.items, name, 7, new Date(now)) : []), [snapshot.items, name, now]);
  const [isRefilling, setRefilling] = useState(false);

  const confirm = (title: string, message: string, action: string, onConfirm: () => void) => {
    if (Platform.OS === 'web') {
      if (window.confirm(`${title}\n${message}`)) onConfirm();
      return;
    }
    Alert.alert(title, message, [
      { text: action, style: 'destructive', onPress: onConfirm },
      { text: 'تراجع', style: 'cancel' },
    ]);
  };

  const confirmDelete = () =>
    confirm('حذف الدواء؟', 'سيُحذف الدواء وكل جرعاته المجدولة وسجل التزامه.', 'حذف الدواء', () => {
      removeMedicationCompletely(name!);
      if (router.canGoBack()) router.back();
      else router.replace('/(tabs)/medications');
    });

  const shiftAll = () => {
    const apply = (minutes: number) => shiftUpcomingDoses(name!, minutes);
    if (Platform.OS === 'web') {
      const value = window.prompt('تقديم أو تأخير كل الجرعات القادمة (بالدقائق، سالب للتبكير):', '30');
      const minutes = Number(value);
      if (value && Number.isFinite(minutes) && minutes !== 0) apply(minutes);
      return;
    }
    Alert.alert('تحريك الجرعات القادمة', 'تُطبَّق الإزاحة على كل الجرعات المعلّقة القادمة لهذا الدواء.', [
      { text: 'أبكر ساعة', onPress: () => apply(-60) },
      { text: 'أبكر ٣٠ دقيقة', onPress: () => apply(-30) },
      { text: 'أخّر ٣٠ دقيقة', onPress: () => apply(30) },
      { text: 'أخّر ساعة', onPress: () => apply(60) },
      { text: 'تراجع', style: 'cancel' },
    ]);
  };

  if (!info) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.background }}>
        <ScreenHeader title="تفاصيل الدواء" />
        <View style={{ flex: 1, justifyContent: 'center' }}>
          <EmptyState icon="medkit-outline" title="تم حذف هذا الدواء" detail="لم يبقَ لهذا الدواء بطاقة في جدولك." />
        </View>
      </View>
    );
  }

  const nextDose = doses.find((d) => d.status === 'pending');
  const finished = isCourseFinished(info);
  const stockTint = finished ? colors.textSecondary : isLowStock(info) ? colors.alert : colors.success;
  const finishThisCourse = () => confirmFinishCourse(info.name, () => finishCourse(info.name));
  const distinctMinutes = [...new Set(doses.map((d) => new Date(d.time).getHours() * 60 + new Date(d.time).getMinutes()))];
  const otherNames = snapshot.medications.map((m) => m.name).filter((n) => n !== info.name);

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="تفاصيل الدواء" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 4, gap: metrics.cardSpacing, paddingBottom: 110 + insets.bottom }} showsVerticalScrollIndicator={false}>
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          <View style={{ width: 80, height: 80, borderRadius: 20, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
            <PillVisual shape={info.shape} color={info.color} size={64} />
          </View>
          <View style={{ flex: 1, gap: 6 }}>
            <T weight="bold" size={20}>{info.name}</T>
            {info.dosage ? <T size={14} color={colors.textSecondary}>{info.dosage}</T> : null}
            <View style={{ flexDirection: 'row', gap: 6, flexWrap: 'wrap' }}>
              {info.isCritical ? <Badge tint={colors.alert} title="دواء حرج" /> : null}
              {finished ? <Badge tint={isStoppedByDoctor(info) ? colors.alert : colors.textSecondary} title={courseEndTitle(info)} icon={isStoppedByDoctor(info) ? 'hand-left-outline' : 'ribbon-outline'} /> : null}
              {nextDose ? <Badge tint={colors.warning} title={`التالية ${formatTime(new Date(nextDose.time))}`} icon="time-outline" /> : null}
            </View>
          </View>
        </Card>

        <Card>
          <CardHeader title="مخزون العلبة" icon="cube" tint={stockTint} />
          <View style={{ flexDirection: 'row', alignItems: 'baseline', gap: 6 }}>
            <T weight="bold" size={40} color={!finished && isLowStock(info) ? colors.alert : colors.textPrimary}>{toArabicDigits(info.remainingCount)}</T>
            <T size={14} color={colors.textSecondary}>حبة متبقية من {toArabicDigits(info.packageSize)}</T>
          </View>
          <View style={{ marginTop: 6 }}>
            <StockBar info={info} />
          </View>
          {finished ? (
            <>
              <T size={13} weight="semibold" color={colors.textSecondary} style={{ marginTop: 8 }}>
                {isStoppedByDoctor(info)
                  ? `أُوقف بأمر الطبيب ${formatDate(new Date(info.courseEndedAt!))}${info.courseEndNote ? ` (${info.courseEndNote})` : ''}. لا جرعات قادمة ولا تذكير بإعادة الصرف؛ يبقى الدواء وسجله هنا، ولا تستأنفه إلا بتوجيه الطبيب.`
                  : info.courseEndReason === 'outOfStock'
                    ? `توقف بسبب نفاد المخزون ${formatDate(new Date(info.courseEndedAt!))}. أعد الصرف ليعود إلى الجدول.`
                    : `انتهى العلاج ${formatDate(new Date(info.courseEndedAt!))}. لا جرعات قادمة ولا تذكير بإعادة الصرف؛ يبقى الدواء وسجله هنا.`}
              </T>
              <View style={{ marginTop: 12 }}>
                <PrimaryButton title="استئناف العلاج" icon="play" tint={colors.success} height={48} onPress={() => resumeCourse(info.name)} />
              </View>
            </>
          ) : (
            <>
              <T size={13} color={colors.textSecondary} style={{ marginTop: 8 }}>
                {isLowStock(info)
                  ? 'اقترب نفاد العلبة. أعد الصرف الآن، أو اختر «انتهى العلاج» إن انتهت فترة الاستخدام المخططة.'
                  : `سيصلك تنبيه عندما يتبقى ${toArabicDigits(info.lowStockThreshold)} حبات أو أقل.`}
              </T>
              <View style={{ marginTop: 12 }}>
                <PrimaryButton title="إعادة الصرف" icon="refresh" tint={colors.success} height={48} onPress={() => setRefilling(true)} />
              </View>
              <Pressable onPress={finishThisCourse} accessibilityRole="button" style={({ pressed }) => ({ marginTop: 4, height: metrics.minTouch, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, opacity: pressed ? 0.7 : 1 })}>
                <Ionicons name="ribbon-outline" size={16} color={colors.textPrimary} />
                <T size={14} weight="semibold">انتهى العلاج، لا حاجة لجرعات أخرى</T>
              </Pressable>
            </>
          )}
        </Card>

        <Card>
          <CardHeader title="التكرار والتعليمات" icon="repeat" tint={colors.warning} />
          <FormRow icon="time-outline" title="أوقات الجرعات">
            <View style={{ flexDirection: 'row', gap: 6, flexWrap: 'wrap', justifyContent: 'flex-end' }}>
              {distinctMinutes.slice(0, 4).map((m) => (
                <View key={m} style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 10, backgroundColor: colors.field }}>
                  <T size={12} weight="semibold">{minutesLabel(m)}</T>
                </View>
              ))}
            </View>
          </FormRow>
          <Divider />
          <FormRow icon="calendar-outline" title="الجرعات المجدولة">
            <T size={14} weight="semibold" color={colors.textSecondary}>{toArabicDigits(doses.length)} جرعة</T>
          </FormRow>
          <Divider />
          <FormRow icon={instructionIcons[info.instruction]} title="طريقة التناول">
            <T size={14} weight="semibold" color={colors.warning}>{instructionTitles[info.instruction]}</T>
          </FormRow>
          <Divider />
          <Pressable onPress={shiftAll} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
            <Ionicons name="swap-horizontal-outline" size={18} color={colors.tint} style={{ width: 24, textAlign: 'center' }} />
            <T size={14} weight="semibold" color={colors.tint} style={{ flex: 1 }}>تحريك كل الجرعات القادمة</T>
            <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
          </Pressable>
        </Card>

        <ClinicalProfileCard info={info} otherMedicationNames={otherNames} />

        <AdherenceHistoryCard history={history} />

        <DoseLogCard doses={doses} now={now} onTaken={markTaken} onSnooze={snooze} onSkip={skip} />
      </ScrollView>

      <View style={{ position: 'absolute', bottom: 0, start: 0, end: 0, paddingHorizontal: metrics.screenMargin, paddingBottom: insets.bottom + 8 }}>
        <Card style={{ flexDirection: 'row', padding: 8, borderRadius: 24 }}>
          <BarButton icon="create-outline" title="تعديل" tint={colors.tint} onPress={() => router.push({ pathname: '/add-medication', params: { name: info.name } })} />
          <BarButton icon="refresh" title="إعادة الصرف" tint={colors.success} onPress={() => setRefilling(true)} />
          {finished ? (
            <BarButton icon="play" title="استئناف" tint={colors.warning} onPress={() => resumeCourse(info.name)} />
          ) : (
            <BarButton icon="ribbon-outline" title="انتهى العلاج" tint={colors.textSecondary} onPress={finishThisCourse} />
          )}
          <BarButton icon="trash-outline" title="حذف" tint={colors.alert} onPress={confirmDelete} />
        </Card>
      </View>

      <RefillWindow
        visible={isRefilling}
        info={info}
        onClose={() => setRefilling(false)}
        onFull={() => {
          refillMedication(info.name);
          setRefilling(false);
        }}
        onSave={(updated) => {
          // إعادة الصرف تستأنف علاجاً كان المستخدم قد أعلن انتهاءه.
          updateMedication({ ...updated, courseEndedAt: null, courseEndReason: null, courseEndNote: null });
          setRefilling(false);
        }}
      />
    </View>
  );
}

function Badge({ tint, title, icon }: { tint: string; title: string; icon?: IconName }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4, paddingHorizontal: 8, paddingVertical: 4, borderRadius: 12, backgroundColor: tint + '24' }}>
      {icon ? <Ionicons name={icon} size={11} color={tint} /> : null}
      <T size={11} weight="bold" color={tint}>{title}</T>
    </View>
  );
}

function BarButton({ icon, title, tint, onPress }: { icon: IconName; title: string; tint: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ flex: 1, height: 56, alignItems: 'center', justifyContent: 'center', gap: 4, opacity: pressed ? 0.7 : 1 })}>
      <Ionicons name={icon} size={20} color={tint} />
      <T size={11} weight="semibold">{title}</T>
    </Pressable>
  );
}

/** سجل الالتزام لآخر سبعة أيام: مربع لكل يوم بلون حالته. */
function AdherenceHistoryCard({ history }: { history: DayAdherence[] }) {
  const colors = useColors();
  const total = (day: DayAdherence) => day.taken + day.skipped + day.missed;
  const totals = history.reduce((acc, day) => ({ taken: acc.taken + day.taken, total: acc.total + total(day) }), { taken: 0, total: 0 });
  const colorFor = (day: DayAdherence) => {
    const t = total(day);
    if (t === 0) return colors.field;
    if (day.taken === t) return colors.success;
    if (day.taken === 0) return colors.alert;
    return colors.warning;
  };
  return (
    <Card>
      <CardHeader title="الالتزام في آخر ٧ أيام" icon="bar-chart" tint={colors.appointment} />
      <View style={{ flexDirection: 'row', gap: 8, paddingTop: 4 }}>
        {history.map((day) => {
          const t = total(day);
          return (
            <View key={day.day.toDateString()} style={{ flex: 1, alignItems: 'center', gap: 6 }}>
              <View style={{ alignSelf: 'stretch', height: 34, borderRadius: 8, backgroundColor: colorFor(day), alignItems: 'center', justifyContent: 'center' }}>
                {t > 0 ? <T size={10} weight="bold" color="#fff">{toArabicDigits(day.taken)}/{toArabicDigits(t)}</T> : null}
              </View>
              <T size={10} color={colors.textSecondary}>{day.day.toLocaleDateString('ar', { weekday: 'narrow' })}</T>
            </View>
          );
        })}
      </View>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingTop: 10 }}>
        <Legend color={colors.success} title="تم" />
        <Legend color={colors.warning} title="جزئي" />
        <Legend color={colors.alert} title="فائت" />
        <View style={{ flex: 1 }} />
        {totals.total > 0 ? <T size={12} weight="bold">{toArabicDigits(totals.taken)} من {toArabicDigits(totals.total)}</T> : null}
      </View>
    </Card>
  );
}

function Legend({ color, title }: { color: string; title: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
      <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: color }} />
      <T size={10} color={colors.textSecondary}>{title}</T>
    </View>
  );
}

/** سجل الجرعات: الأحدث أولاً، مع إجراءات سريعة للجرعات المعلّقة التي حان وقتها. */
function DoseLogCard({ doses, now, onTaken, onSnooze, onSkip }: { doses: ReminderItem[]; now: number; onTaken: (id: string) => void; onSnooze: (id: string) => void; onSkip: (id: string) => void }) {
  const colors = useColors();
  const recent = [...doses].sort((a, b) => new Date(b.time).getTime() - new Date(a.time).getTime()).slice(0, 14);
  return (
    <Card>
      <CardHeader title="سجل الجرعات" icon="clipboard" tint={colors.tint} />
      {recent.length === 0 ? <T size={13} color={colors.textSecondary}>لا جرعات مسجّلة.</T> : null}
      {recent.map((dose, index) => {
        const time = new Date(dose.time);
        const due = isDoseActionable(dose, now);
        return (
          <View key={dose.id}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
              <StatusDot status={dose.status} isUpcoming={time.getTime() > now} skipReason={dose.skipReason ?? null} />
              <View style={{ flex: 1, gap: 1 }}>
                <T size={14} weight="semibold">{time.toLocaleDateString('ar', { weekday: 'short', day: 'numeric', month: 'short' })}</T>
                <T size={12} color={colors.textSecondary}>{formatTime(time)}</T>
              </View>
              {due ? (
                <View style={{ flexDirection: 'row', gap: 2 }}>
                  <IconButton icon="checkmark-circle" label="تم التناول" tint={colors.success} onPress={() => onTaken(dose.id)} />
                  <IconButton icon="alarm-outline" label="تأجيل ١٥ دقيقة" tint={colors.warning} onPress={() => onSnooze(dose.id)} />
                  <IconButton icon="close-circle-outline" label="تخطي" tint={colors.textSecondary} onPress={() => onSkip(dose.id)} />
                </View>
              ) : (
                <DoseStatusText dose={dose} now={now} />
              )}
            </View>
            {index < recent.length - 1 ? <Divider /> : null}
          </View>
        );
      })}
    </Card>
  );
}

function StatusDot({ status, isUpcoming, skipReason }: { status: DoseStatus; isUpcoming: boolean; skipReason: SkipReason | null }) {
  const colors = useColors();
  const tint = status === 'taken' ? colors.success : status === 'skipped' ? (skipReason === 'stoppedByDoctor' ? colors.alert : colors.textSecondary) : isUpcoming ? colors.warning : colors.alert;
  const icon: IconName =
    status === 'taken'
      ? 'checkmark-circle'
      : status === 'skipped'
        ? skipReason === 'stoppedByDoctor'
          ? 'hand-left'
          : skipReason === 'outOfStock'
            ? 'cube'
            : 'remove-circle'
        : isUpcoming
          ? 'ellipse-outline'
          : 'alert-circle';
  return (
    <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: tint + '1F', alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={18} color={tint} />
    </View>
  );
}

function DoseStatusText({ dose, now }: { dose: ReminderItem; now: number }) {
  const colors = useColors();
  const isUpcoming = new Date(dose.time).getTime() > now;
  const tint =
    dose.status === 'taken'
      ? colors.success
      : dose.status === 'skipped'
        ? dose.skipReason === 'stoppedByDoctor'
          ? colors.alert
          : colors.textSecondary
        : isUpcoming
          ? colors.warning
          : colors.alert;
  const title = dose.status === 'pending' ? (isUpcoming ? 'قادمة' : 'فائتة') : doseStatusTitle(dose, now);
  return <Badge tint={tint} title={title} />;
}

function IconButton({ icon, label, tint, onPress }: { icon: IconName; label: string; tint: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} accessibilityLabel={label} accessibilityRole="button" hitSlop={4} style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={24} color={tint} />
    </Pressable>
  );
}

/** نافذة إعادة التعبئة: حجم العلبة والمتبقي بعدّادات، أو تعبئة كاملة بضغطة. */
function RefillWindow({ visible, info, onClose, onFull, onSave }: { visible: boolean; info: MedicationInfo; onClose: () => void; onFull: () => void; onSave: (updated: MedicationInfo) => void }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const [packageSize, setPackageSize] = useState(info.packageSize);
  const [remaining, setRemaining] = useState(info.remainingCount);
  const [threshold, setThreshold] = useState(info.lowStockThreshold);

  const step = (icon: IconName, title: string, value: number, min: number, max: number, onChange: (v: number) => void) => (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T style={{ flex: 1 }}>{title}</T>
      <T weight="bold" color={colors.success} style={{ minWidth: 32 }} center>{toArabicDigits(value)}</T>
      <Pressable onPress={() => onChange(Math.max(min, value - 1))} disabled={value <= min} accessibilityLabel={`إنقاص ${title}`} style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center', opacity: value <= min ? 0.35 : 1 }}>
        <Ionicons name="remove" size={18} color={colors.textPrimary} />
      </Pressable>
      <Pressable onPress={() => onChange(Math.min(max, value + 1))} disabled={value >= max} accessibilityLabel={`زيادة ${title}`} style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center', opacity: value >= max ? 0.35 : 1 }}>
        <Ionicons name="add" size={18} color={colors.textPrimary} />
      </Pressable>
    </View>
  );

  return (
    <Modal
      visible={visible}
      transparent
      animationType="fade"
      onRequestClose={onClose}
      onShow={() => {
        setPackageSize(info.packageSize);
        setRemaining(info.remainingCount);
        setThreshold(info.lowStockThreshold);
      }}
    >
      <View style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.4)', justifyContent: 'center', padding: metrics.screenMargin, direction: 'rtl' }}>
        <View style={{ backgroundColor: colors.background, borderRadius: metrics.cardRadius, overflow: 'hidden', paddingBottom: 8 }}>
          <View style={{ marginTop: -insets.top }}>
            <ScreenHeader title="إعادة التعبئة" backIcon="close" onBack={onClose} />
          </View>
          <View style={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }}>
            <Card>
              <CardHeader title={info.name} icon="cube" tint={colors.success} />
              {step('cube-outline', 'حبات العلبة الكاملة', packageSize, 1, 365, (v) => { setPackageSize(v); setRemaining((r) => Math.min(r, v)); })}
              <Divider />
              {step('list-outline', 'المتبقي الآن', remaining, 0, packageSize, setRemaining)}
              <Divider />
              {step('notifications-outline', 'تنبيه عند تبقّي', threshold, 0, packageSize, setThreshold)}
            </Card>
            <PrimaryButton
              title={`تعبئة كاملة (${toArabicDigits(packageSize)})`}
              icon="refresh"
              tint={colors.success}
              height={48}
              onPress={() => {
                if (packageSize === info.packageSize && threshold === info.lowStockThreshold) onFull();
                else onSave({ ...info, packageSize, remainingCount: packageSize, lowStockThreshold: threshold });
              }}
            />
            <Pressable onPress={() => onSave({ ...info, packageSize, remainingCount: Math.min(remaining, packageSize), lowStockThreshold: threshold })} accessibilityRole="button" style={{ height: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
              <T size={14} weight="semibold">حفظ الكمية المدخلة</T>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
