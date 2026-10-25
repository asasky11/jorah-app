import { TAB_BAR_INSET } from './_layout';
import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { AppointmentRow } from '@/components/appointments/AppointmentRow';
import { MonthGrid, addMonths, hijriMonthTitle, monthTitle, startOfMonth } from '@/components/calendar/MonthGrid';
import { DoseActionSheet } from '@/components/home/DoseActionSheet';
import { UpcomingDoseNotice } from '@/components/home/NextDoseCard';
import { Card, CardHeader, Divider, Ionicons, PillIcon, ProgressRing, T, type IconName } from '@/components/ui';
import { appointmentConflicts, appointmentsInMonth, doseStatusTitle, eventTypesByDay, formatTime, isDoseUpcoming, monthlyAdherence, type ReminderItem, type ReminderType } from '@/lib/model';
import { useStore, useToday } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

type CalendarFilter = 'all' | 'medications' | 'appointments';
const filters: { value: CalendarFilter; title: string; icon: IconName }[] = [
  { value: 'all', title: 'الكل', icon: 'grid-outline' },
  { value: 'medications', title: 'الأدوية', icon: 'medical-outline' },
  { value: 'appointments', title: 'المواعيد', icon: 'medkit-outline' },
];
const allows = (filter: CalendarFilter, type: ReminderType) =>
  filter === 'all' || (filter === 'medications' ? type === 'medication' : type === 'appointment');

/** شاشة التقويم الشهري: شبكة بنقاط ملونة، فلتر، ملخص الالتزام والتعارضات، وأحداث اليوم المختار. */
export default function CalendarScreen() {
  const colors = useColors();
  const { snapshot } = useStore();
  const now = useNow();
  const [selected, setSelected] = useState(() => new Date());
  const [month, setMonth] = useState(() => startOfMonth(new Date()));
  const [filter, setFilter] = useState<CalendarFilter>('all');
  const day = useToday(selected);

  const types = useMemo(() => eventTypesByDay(snapshot.items), [snapshot.items]);
  const adherence = useMemo(() => monthlyAdherence(snapshot.items, month, new Date(now)), [snapshot.items, month, now]);
  const appointments = useMemo(() => appointmentsInMonth(snapshot.items, month), [snapshot.items, month]);
  const conflicts = useMemo(() => appointmentConflicts(snapshot.items, month), [snapshot.items, month]);
  const percent = adherence.due ? Math.round((adherence.taken / adherence.due) * 100) : 0;
  const hijri = hijriMonthTitle(month);

  const select = (date: Date) => {
    setSelected(date);
    if (date.getMonth() !== month.getMonth() || date.getFullYear() !== month.getFullYear()) setMonth(startOfMonth(date));
  };
  const goToToday = () => {
    const today = new Date();
    setSelected(today);
    setMonth(startOfMonth(today));
  };

  const medications = allows(filter, 'medication') ? day.doses : [];
  const dayAppointments = allows(filter, 'appointment') ? day.appointments : [];

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 8, paddingBottom: 4 }}>
        <T weight="bold" size={22}>
          التقويم
        </T>
      </View>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: TAB_BAR_INSET + 16 }} showsVerticalScrollIndicator={false}>
        {/* ترويسة الشهر */}
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 8, paddingVertical: 8, paddingHorizontal: 8, borderRadius: 16 }}>
          <IconButton icon="chevron-forward" label="الشهر السابق" onPress={() => setMonth((m) => addMonths(m, -1))} />
          <View style={{ flex: 1, alignItems: 'center', gap: 1 }}>
            <T weight="bold" size={16} center>
              {monthTitle(month)}
            </T>
            {!!hijri && (
              <T size={11} color={colors.textSecondary} center>
                {hijri}
              </T>
            )}
          </View>
          <Pressable onPress={goToToday} accessibilityRole="button" style={{ height: 30, paddingHorizontal: 10, borderRadius: 15, backgroundColor: colors.success + '24', justifyContent: 'center' }}>
            <T weight="bold" size={12} color={colors.success}>
              اليوم
            </T>
          </Pressable>
          <IconButton icon="chevron-back" label="الشهر التالي" onPress={() => setMonth((m) => addMonths(m, 1))} />
        </Card>

        {/* الفلتر */}
        <View style={{ flexDirection: 'row', gap: 4, padding: 4, height: 44, borderRadius: 22, backgroundColor: colors.field }}>
          {filters.map((option) => {
            const active = option.value === filter;
            return (
              <Pressable
                key={option.value}
                onPress={() => setFilter(option.value)}
                accessibilityRole="button"
                accessibilityState={{ selected: active }}
                style={{ flex: 1, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, borderRadius: 18, backgroundColor: active ? colors.primary : 'transparent' }}
              >
                <Ionicons name={option.icon} size={15} color={active ? '#fff' : colors.textSecondary} />
                <T weight="semibold" size={14} color={active ? '#fff' : colors.textSecondary} numberOfLines={1}>
                  {option.title}
                </T>
              </Pressable>
            );
          })}
        </View>

        <Card style={{ padding: 12 }}>
          <MonthGrid month={month} selected={selected} onSelect={select} eventTypesByDay={types} allows={(type) => allows(filter, type)} />
        </Card>

        {/* ملخص الشهر */}
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          <ProgressRing progress={adherence.due ? adherence.taken / adherence.due : 0} size={62} color={colors.success}>
            <T weight="bold" size={14} center>
              {adherence.taken}/{adherence.due}
            </T>
          </ProgressRing>
          <View style={{ flex: 1, gap: 4 }}>
            <T weight="bold" size={16}>
              الالتزام هذا الشهر
            </T>
            <T size={13} color={colors.textSecondary}>
              {adherence.due === 0 ? 'لا توجد جرعات مستحقة في هذا الشهر بعد.' : `تناولت ${adherence.taken} من ${adherence.due} جرعة مستحقة (${percent}٪).`}
            </T>
          </View>
          <View style={{ width: 56, height: 56, borderRadius: 14, backgroundColor: colors.appointment + '1F', alignItems: 'center', justifyContent: 'center' }}>
            <T weight="bold" size={18} color={colors.appointment}>
              {appointments.length}
            </T>
            <T size={10} color={colors.textSecondary} style={{ marginTop: -4 }}>
              مواعيد
            </T>
          </View>
        </Card>

        {/* التعارضات */}
        {conflicts.length > 0 && (
          <Card>
            <CardHeader title="تعارض في المواعيد" icon="warning" tint={colors.alert} />
            {conflicts.map(([first, second], index) => (
              <View key={`${first.id}-${second.id}`}>
                <Pressable onPress={() => router.push(`/appointment/${first.id}`)} accessibilityRole="button" style={{ minHeight: metrics.minTouch, justifyContent: 'center', gap: 2 }}>
                  <T weight="semibold" size={14}>
                    {first.title} و{second.title}
                  </T>
                  <T size={12} color={colors.alert}>
                    {new Date(first.time).toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })} • {formatTime(new Date(first.time))} و{formatTime(new Date(second.time))}
                  </T>
                </Pressable>
                {index < conflicts.length - 1 && <Divider />}
              </View>
            ))}
          </Card>
        )}

        {/* أحداث اليوم المختار */}
        <Card>
          <CardHeader title={selected.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })} icon="list-outline" tint={colors.tint} />
          {medications.length === 0 && dayAppointments.length === 0 ? (
            <T size={13} color={colors.textSecondary} center style={{ paddingVertical: 20 }}>
              لا توجد أحداث في هذا اليوم
            </T>
          ) : (
            <View style={{ gap: 10 }}>
              {medications.map((item) => (
                <DoseCard key={item.id} item={item} />
              ))}
              {dayAppointments.map((item) => (
                <AppointmentRow key={item.id} item={item} onPress={() => router.push(`/appointment/${item.id}`)} />
              ))}
            </View>
          )}
        </Card>
      </ScrollView>
    </SafeAreaView>
  );
}

function IconButton({ icon, label, onPress }: { icon: IconName; label: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityLabel={label} accessibilityRole="button" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={22} color={colors.textPrimary} />
    </Pressable>
  );
}

/** بطاقة جرعة في اليوم المختار (MedicationCard في iOS): تم التناول / تأجيل / تخطي عند حلول موعدها، والنقر يفتح الدواء. */
function DoseCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snooze, snapshot } = useStore();
  const now = useNow();
  const time = new Date(item.time);
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const isOverdue = item.status === 'pending' && time.getTime() + 15 * 60000 < now;
  const isUpcoming = isDoseUpcoming(item, now);
  const [showsOptions, setShowsOptions] = useState(false);
  const tint =
    item.status === 'taken' ? colors.success : item.status === 'skipped' ? (item.skipReason === 'stoppedByDoctor' ? colors.alert : colors.textSecondary) : isOverdue ? colors.alert : colors.warning;
  const statusTitle = item.status === 'pending' ? (isOverdue ? 'متأخرة' : 'قادمة') : doseStatusTitle(item, now);

  return (
    <View style={{ padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.field, gap: 10 }}>
      <Pressable onPress={() => router.push(`/medication/${encodeURIComponent(item.title)}`)} accessibilityRole="button" accessibilityHint="يفتح تفاصيل الدواء" style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        {medication ? <PillIcon shape={medication.shape} color={medication.color} size={40} /> : <Ionicons name="medical-outline" size={24} color={colors.success} />}
        <View style={{ flex: 1, gap: 1 }}>
          <T weight="semibold" style={{ textDecorationLine: item.status === 'skipped' ? 'line-through' : 'none' }}>
            {item.title}
          </T>
          <T size={12} color={colors.textSecondary}>
            {formatTime(time)}
            {item.detail ? ` • ${item.detail}` : ''}
          </T>
        </View>
        <View style={{ paddingHorizontal: 10, paddingVertical: 4, borderRadius: 12, backgroundColor: tint + '22', flexDirection: 'row', alignItems: 'center', gap: 4 }}>
          <Ionicons name={item.status === 'taken' ? 'checkmark-circle' : item.status === 'skipped' ? 'remove-circle' : isOverdue ? 'alert-circle' : 'time-outline'} size={14} color={tint} />
          <T weight="semibold" size={12} color={tint}>
            {statusTitle}
          </T>
        </View>
      </Pressable>
      {isUpcoming && <UpcomingDoseNotice time={time} />}
      {item.status === 'pending' && !isUpcoming && (
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <ActionChip title="أخذت الدواء" icon="checkmark-circle-outline" tint={colors.success} onPress={() => markTaken(item.id)} />
          <ActionChip title="تأجيل ١٥ د" icon="alarm-outline" tint={colors.warning} onPress={() => snooze(item.id)} />
          <ActionChip title="خيارات" icon="ellipsis-horizontal-circle-outline" tint={colors.textPrimary} onPress={() => setShowsOptions(true)} />
        </View>
      )}
      <DoseActionSheet item={showsOptions ? item : null} visible={showsOptions} onClose={() => setShowsOptions(false)} />
    </View>
  );
}

function ActionChip({ title, icon, tint, onPress }: { title: string; icon: IconName; tint: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={{ flex: 1, height: 36, borderRadius: 10, backgroundColor: tint + '1F', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 4 }}>
      <Ionicons name={icon} size={15} color={tint} />
      <T weight="semibold" size={12} color={tint} numberOfLines={1}>
        {title}
      </T>
    </Pressable>
  );
}
