import { useMemo, useState } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { AddButton } from '@/components/AddButton';
import { Card, CardHeader, EmptyState, Ionicons, PillIcon, PrimaryButton, ProgressRing, SecondaryButton, T } from '@/components/ui';
import { dayPeriod, formatTime, isSameDay, periodTitles, type DayPeriod, type ReminderItem } from '@/lib/model';
import { useStore, useToday } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** الشاشة الرئيسية (المتابعة اليومية): الترويسة، شريط الأسبوع، الجرعة التالية، وجدول اليوم. */
export default function Home() {
  const colors = useColors();
  const { snapshot, account } = useStore();
  const [selected, setSelected] = useState(() => new Date());
  const day = useToday(selected);
  const isToday = isSameDay(selected, new Date());
  const name = snapshot.profile?.name || account?.displayName || '';

  const byPeriod = useMemo(() => {
    const groups: Partial<Record<DayPeriod, ReminderItem[]>> = {};
    for (const item of day.doses) {
      const period = dayPeriod(new Date(item.time));
      (groups[period] ??= []).push(item);
    }
    return (['morning', 'afternoon', 'evening', 'night'] as DayPeriod[]).filter((p) => groups[p]?.length).map((p) => ({ period: p, items: groups[p]! }));
  }, [day.doses]);

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      {/* الترويسة */}
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14, paddingHorizontal: metrics.screenMargin, paddingTop: 8 }}>
        <View style={{ flex: 1, gap: 2 }}>
          <T weight="bold" size={22} numberOfLines={1}>
            مرحباً، {name} 👋
          </T>
          <T size={13} color={colors.textSecondary}>
            {new Date().toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}
          </T>
        </View>
        <ProgressRing progress={day.doses.length ? day.takenCount / day.doses.length : 0} size={62} color={colors.success}>
          <T weight="bold" size={15} center>
            {day.takenCount}/{day.doses.length}
          </T>
          <T size={10} color={colors.textSecondary} center style={{ marginTop: -4 }}>
            جرعات
          </T>
        </ProgressRing>
      </View>

      <WeekStrip selected={selected} onSelect={setSelected} />

      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 96 }}>
        {isToday && day.nextDue && <NextDoseCard item={day.nextDue} />}

        {day.doses.length === 0 && day.appointments.length === 0 ? (
          <Card>
            <EmptyState icon="calendar-clear-outline" title="لا شيء في هذا اليوم" detail="أضف دواءً بزر + ليظهر جدولك هنا مع التذكيرات." />
          </Card>
        ) : (
          byPeriod.map(({ period, items }) => (
            <Card key={period}>
              <CardHeader
                title={`أدوية ${periodTitles[period]}`}
                icon={period === 'morning' ? 'sunny-outline' : period === 'afternoon' ? 'sunny' : period === 'evening' ? 'partly-sunny-outline' : 'moon-outline'}
                tint={colors.success}
              />
              <View style={{ gap: 10 }}>
                {items.map((item) => (
                  <DoseRow key={item.id} item={item} />
                ))}
              </View>
            </Card>
          ))
        )}

        {day.appointments.length > 0 && (
          <Card>
            <CardHeader title="المواعيد الطبية" icon="medkit-outline" tint={colors.appointment} />
            <View style={{ gap: 10 }}>
              {day.appointments.map((item) => (
                <View key={item.id} style={{ flexDirection: 'row', gap: 12, alignItems: 'center', padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.appointment + '14', borderStartWidth: 3, borderStartColor: colors.appointment }}>
                  <View style={{ flex: 1, gap: 2 }}>
                    <T weight="semibold">{item.title}</T>
                    {!!item.detail && (
                      <T size={13} color={colors.textSecondary}>
                        {item.detail}
                      </T>
                    )}
                  </View>
                  <T weight="bold" size={14} color={colors.appointment}>
                    {formatTime(new Date(item.time))}
                  </T>
                </View>
              ))}
            </View>
          </Card>
        )}
      </ScrollView>

      <AddButton />
    </SafeAreaView>
  );
}

/** شريط الأسبوع من السبت إلى الجمعة مع نقطة لكل يوم فيه أحداث. */
function WeekStrip({ selected, onSelect }: { selected: Date; onSelect: (date: Date) => void }) {
  const colors = useColors();
  const { snapshot } = useStore();
  const days = useMemo(() => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    // بداية الأسبوع يوم السبت (getDay: الأحد = 0 … السبت = 6).
    const start = new Date(today);
    start.setDate(today.getDate() - ((today.getDay() + 1) % 7));
    return Array.from({ length: 7 }, (_, i) => {
      const d = new Date(start);
      d.setDate(start.getDate() + i);
      return d;
    });
  }, []);
  const eventDays = useMemo(() => new Set(snapshot.items.map((item) => new Date(item.time).toDateString())), [snapshot.items]);

  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between', paddingHorizontal: metrics.screenMargin, paddingVertical: 12 }}>
      {days.map((d) => {
        const isSelected = isSameDay(d, selected);
        const isToday = isSameDay(d, new Date());
        return (
          <Pressable
            key={d.toDateString()}
            onPress={() => onSelect(d)}
            accessibilityState={{ selected: isSelected }}
            style={{ width: 46, height: 66, borderRadius: 14, alignItems: 'center', justifyContent: 'center', gap: 2, backgroundColor: isSelected ? colors.primary : 'transparent' }}
          >
            <T size={11} color={isSelected ? '#fff' : colors.textSecondary} center>
              {d.toLocaleDateString('ar', { weekday: 'short' })}
            </T>
            <T weight="bold" size={17} color={isSelected ? '#fff' : isToday ? colors.success : colors.textPrimary} center>
              {d.getDate()}
            </T>
            <View style={{ width: 5, height: 5, borderRadius: 3, backgroundColor: eventDays.has(d.toDateString()) ? (isSelected ? '#fff' : colors.success) : 'transparent' }} />
          </Pressable>
        );
      })}
    </View>
  );
}

/** بطاقة الجرعة التالية بإطار ملون حين يحين وقتها، مع «تم التناول» و«تأجيل ١٥ دقيقة». */
function NextDoseCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snooze, snapshot } = useStore();
  const now = useNow();
  const time = new Date(item.time);
  const isDue = time.getTime() <= now;
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const minutesLeft = Math.round((time.getTime() - now) / 60000);

  return (
    <Card style={{ borderWidth: 2, borderColor: isDue ? colors.warning : colors.success + '55' }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, marginBottom: 10 }}>
        <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="medical" size={20} color="#fff" />
        </View>
        <T weight="bold" color={isDue ? colors.alert : colors.success} style={{ flex: 1 }}>
          {isDue ? 'حان وقت الجرعة' : minutesLeft < 60 ? `بعد ${minutesLeft} دقيقة` : 'الجرعة التالية'}
        </T>
        <View style={{ paddingHorizontal: 10, height: 30, borderRadius: 15, backgroundColor: colors.field, flexDirection: 'row', alignItems: 'center', gap: 4 }}>
          <Ionicons name="time-outline" size={14} color={colors.textPrimary} />
          <T weight="bold" size={13}>
            {formatTime(time)}
          </T>
        </View>
      </View>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        {medication && <PillIcon shape={medication.shape} color={medication.color} size={48} />}
        <View style={{ flex: 1 }}>
          <T weight="bold" size={22}>
            {item.title}
          </T>
          {!!item.detail && <T color={colors.textSecondary}>{item.detail}</T>}
        </View>
      </View>
      <View style={{ flexDirection: 'row', gap: 10, marginTop: 14 }}>
        <PrimaryButton title="تم التناول" icon="checkmark" onPress={() => markTaken(item.id)} height={48} style={{ flex: 1 }} />
        <SecondaryButton title="تأجيل ١٥ د" icon="alarm-outline" onPress={() => snooze(item.id)} color={colors.warning} style={{ flex: 1, backgroundColor: colors.warning + '1F', borderWidth: 0 }} />
      </View>
    </Card>
  );
}

/** صف جرعة في جدول اليوم مع زر تأكيد التناول، أو حالتها إن أُكّدت أو تُخطّيت. */
function DoseRow({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snapshot } = useStore();
  const now = useNow();
  const time = new Date(item.time);
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const isOverdue = item.status === 'pending' && time.getTime() + 15 * 60000 < now;
  const tint = item.status === 'taken' ? colors.success : item.status === 'skipped' ? colors.textSecondary : isOverdue ? colors.alert : colors.warning;

  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 10, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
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
      {item.status === 'pending' ? (
        <Pressable
          onPress={() => markTaken(item.id)}
          accessibilityLabel={`تأكيد تناول ${item.title}`}
          style={{ height: 34, paddingHorizontal: 12, borderRadius: 10, backgroundColor: tint + '22', flexDirection: 'row', alignItems: 'center', gap: 4 }}
        >
          <Ionicons name={isOverdue ? 'alert-circle' : 'ellipse-outline'} size={15} color={tint} />
          <T weight="semibold" size={13} color={tint}>
            {isOverdue ? 'متأخرة' : 'تناول'}
          </T>
        </Pressable>
      ) : (
        <Ionicons name={item.status === 'taken' ? 'checkmark-circle' : 'remove-circle'} size={28} color={tint} />
      )}
    </View>
  );
}
