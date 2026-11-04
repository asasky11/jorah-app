import { router } from 'expo-router';
import * as Linking from 'expo-linking';
import type { ReactNode } from 'react';
import { ActionSheetIOS, Alert, Platform, Pressable, ScrollView, View } from 'react-native';

import { Card, Ionicons, T, type IconName } from '@/components/ui';
import { dayPeriod, formatTime, isDoseUpcoming, isSameDay, periodTitles, toArabicDigits, type DayPeriod, type DoseStatus, type ReminderItem } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

const CARD_WIDTH = 240;
const CARD_HEIGHT = 76;

export const periodIcons: Record<DayPeriod, IconName> = {
  morning: 'sunny-outline',
  afternoon: 'sunny',
  evening: 'partly-sunny-outline',
  night: 'moon-outline',
};

/**
 * جدول اليوم (TodayTimelineView): حاوية للأدوية وحاوية للمواعيد، وكل حاوية تعرض بطاقاتها بتمرير أفقي.
 * المواعيد تفتح /appointment/[id]، والجرعات تفتح /medication/[name].
 */
export function TodayTimeline({ doses, appointments }: { doses: ReminderItem[]; appointments: ReminderItem[] }) {
  const colors = useColors();
  return (
    <>
      <ReminderSection title="أدوية اليوم" icon="medkit" tint={colors.success} count={doses.length} emptyMessage="لا توجد أدوية مجدولة في هذا اليوم">
        {doses.map((item) => (
          <MedicationCard key={item.id} item={item} />
        ))}
      </ReminderSection>
      <ReminderSection title="المواعيد الطبية" icon="pulse" tint={colors.appointment} count={appointments.length} emptyMessage="لا توجد مواعيد طبية في هذا اليوم">
        {appointments.map((item) => (
          <AppointmentCard key={item.id} item={item} />
        ))}
      </ReminderSection>
    </>
  );
}

/** حاوية قسم: ترويسة بأيقونة وعدّاد، وبداخلها شريط بطاقات أفقي قابل للسحب. */
function ReminderSection({ title, icon, tint, count, emptyMessage, children }: { title: string; icon: IconName; tint: string; count: number; emptyMessage: string; children: ReactNode }) {
  const colors = useColors();
  return (
    <Card>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 12 }}>
        <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: tint + '24', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={icon} size={15} color={tint} />
        </View>
        <T weight="bold" size={16} style={{ flex: 1 }}>
          {title}
        </T>
        {count > 0 && (
          <View style={{ paddingHorizontal: 8, height: 22, borderRadius: 11, backgroundColor: tint + '24', justifyContent: 'center' }}>
            <T weight="bold" size={12} color={tint}>
              {toArabicDigits(count)}
            </T>
          </View>
        )}
      </View>
      {count === 0 ? (
        <View style={{ minHeight: 60, justifyContent: 'center' }}>
          <T size={13} color={colors.textSecondary}>
            {emptyMessage}
          </T>
        </View>
      ) : (
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          snapToInterval={CARD_WIDTH + 12}
          decelerationRate="fast"
          style={{ marginHorizontal: -metrics.cardPadding }}
          contentContainerStyle={{ paddingHorizontal: metrics.cardPadding, gap: 12 }}
        >
          {children}
        </ScrollView>
      )}
    </Card>
  );
}

/** مؤشر حالة الجرعة (StatusBadge): في الانتظار / تم / تم التخطي. */
function StatusBadge({ status, isCritical }: { status: DoseStatus; isCritical: boolean }) {
  const colors = useColors();
  const tint = status === 'taken' ? colors.success : status === 'skipped' ? colors.textSecondary : isCritical ? colors.alert : colors.primary;
  const icon: IconName = status === 'taken' ? 'checkmark' : status === 'skipped' ? 'close' : 'hourglass-outline';
  const label = status === 'taken' ? 'تم التناول' : status === 'skipped' ? 'تم التخطي' : 'لم يحن بعد';
  return (
    <View accessibilityLabel={label} style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={18} color="#fff" />
    </View>
  );
}

/**
 * بطاقة دواء في جدول اليوم (MedicationCard): ضغطة تفتح تفاصيل الدواء، وضغطة مطوّلة تعرض الإجراءات
 * إن حان وقت الجرعة أو فات؛ الجرعة القادمة تعرض تنويهاً بموعدها فقط.
 */
function MedicationCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snooze, skip } = useStore();
  const time = new Date(item.time);
  const period = dayPeriod(time);

  const showActions = () => {
    if (item.status !== 'pending') return;
    if (isDoseUpcoming(item)) {
      Alert.alert(item.title, `القادمة • ${formatTime(time)}\nيمكنك تأكيدها عند حلول موعدها.`);
      return;
    }
    const actions = [
      { title: 'تم التناول', run: () => markTaken(item.id) },
      { title: 'تأجيل ١٥ دقيقة', run: () => snooze(item.id) },
      { title: 'تخطي', run: () => skip(item.id), destructive: true },
    ];
    if (Platform.OS === 'ios') {
      ActionSheetIOS.showActionSheetWithOptions(
        { title: item.title, options: [...actions.map((a) => a.title), 'إلغاء'], cancelButtonIndex: 3, destructiveButtonIndex: 2 },
        (index) => actions[index]?.run()
      );
      return;
    }
    Alert.alert(item.title, item.detail, [
      ...actions.map((a) => ({ text: a.title, onPress: a.run, style: a.destructive ? ('destructive' as const) : ('default' as const) })),
      { text: 'إلغاء', style: 'cancel' },
    ]);
  };

  return (
    <Pressable
      onPress={() => router.push({ pathname: '/medication/[name]', params: { name: item.title } })}
      onLongPress={showActions}
      accessibilityRole="button"
      accessibilityHint="يفتح تفاصيل الدواء؛ اضغط مطوّلاً للإجراءات"
      style={({ pressed }) => ({
        width: CARD_WIDTH,
        height: CARD_HEIGHT,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        paddingHorizontal: 14,
        borderRadius: 16,
        backgroundColor: colors.field,
        opacity: item.status === 'pending' ? (pressed ? 0.8 : 1) : 0.7,
      })}
    >
      <StatusBadge status={item.status} isCritical={item.isCritical} />
      <View style={{ flex: 1, gap: 3 }}>
        <T weight="semibold" size={14} numberOfLines={1}>
          {item.title}
        </T>
        <T size={12} color={colors.textSecondary} numberOfLines={1}>
          {item.detail}
        </T>
      </View>
      <View style={{ alignItems: 'flex-end', gap: 4 }}>
        <T weight="bold" size={14}>
          {formatTime(time)}
        </T>
        <Ionicons name={periodIcons[period]} size={13} color={colors.warning} accessibilityLabel={periodTitles[period]} />
      </View>
    </Pressable>
  );
}

/** بطاقة موعد طبي (AppointmentCard) بلون مميز، مع زر الموقع كأيقونة؛ النقر يفتح التفاصيل. */
function AppointmentCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const time = new Date(item.time);
  const isToday = isSameDay(time, new Date());
  return (
    <Pressable
      onPress={() => router.push({ pathname: '/appointment/[id]', params: { id: item.id } })}
      accessibilityRole="button"
      accessibilityHint="يفتح تفاصيل الموعد"
      style={({ pressed }) => ({
        width: CARD_WIDTH,
        height: CARD_HEIGHT,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        paddingHorizontal: 14,
        borderRadius: 16,
        backgroundColor: colors.appointment + '14',
        opacity: pressed ? 0.8 : 1,
      })}
    >
      <View style={{ width: 4, height: 44, borderRadius: 2, backgroundColor: colors.appointment }} />
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={14} numberOfLines={1}>
          {item.title}
        </T>
        {!!item.detail && (
          <T size={12} color={colors.textSecondary} numberOfLines={1}>
            {item.detail}
          </T>
        )}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
          <Ionicons name="time-outline" size={12} color={colors.appointment} />
          <T size={12} weight="semibold" color={colors.appointment} numberOfLines={1}>
            {formatTime(time)}
            {!isToday ? ` • ${time.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })}` : ''}
          </T>
        </View>
      </View>
      {!!item.location && (
        <Pressable
          onPress={() => Linking.openURL(`https://maps.google.com/?q=${encodeURIComponent(item.location ?? '')}`)}
          accessibilityLabel="فتح موقع العيادة"
          hitSlop={6}
          style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}
        >
          <Ionicons name="map" size={18} color={colors.appointment} />
        </Pressable>
      )}
    </Pressable>
  );
}
