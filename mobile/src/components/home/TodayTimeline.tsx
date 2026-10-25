import { router } from 'expo-router';
import * as Linking from 'expo-linking';
import { useState, type ReactNode } from 'react';
import { LayoutAnimation, Pressable, ScrollView, View } from 'react-native';

import { DoseActionSheet } from '@/components/home/DoseActionSheet';
import { Card, Ionicons, PillIcon, PrimaryButton, T, type IconName } from '@/components/ui';
import {
  dayPeriod,
  doseStatusTitle,
  formatTime,
  groupDoses,
  isDoseOverdue,
  isSameDay,
  periodTitles,
  toArabicDigits,
  type DayPeriod,
  type ReminderItem,
} from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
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
 * جدول اليوم (TodayTimelineView): حاوية للأدوية وحاوية للمواعيد.
 * أدوية اليوم تُعرض بمنطق تجربة المريض: ما يجب أخذه الآن ظاهرٌ بأزراره، وما لم يحن وقته بعد مطويٌّ
 * حتى موعده (يُفتح للاطّلاع فقط)، وما حُسم مطويٌّ أيضاً. أيام أخرى تُعرض كسجل أو كجدول للعلم.
 */
export function TodayTimeline({ doses, appointments, date }: { doses: ReminderItem[]; appointments: ReminderItem[]; date: Date }) {
  const colors = useColors();
  return (
    <>
      <MedicationsContainer doses={doses} date={date} />
      <ReminderSection title="المواعيد الطبية" icon="pulse" tint={colors.appointment} count={appointments.length} emptyMessage="لا توجد مواعيد طبية في هذا اليوم">
        {appointments.map((item) => (
          <AppointmentCard key={item.id} item={item} />
        ))}
      </ReminderSection>
    </>
  );
}

function MedicationsContainer({ doses, date }: { doses: ReminderItem[]; date: Date }) {
  const colors = useColors();
  const now = useNow();
  const isToday = isSameDay(date, new Date(now));
  const groups = groupDoses(doses, now);
  const takenCount = doses.filter((d) => d.status === 'taken').length;
  const [sheetItem, setSheetItem] = useState<ReminderItem | null>(null);
  const [showUpcoming, setShowUpcoming] = useState(false);
  const [showDone, setShowDone] = useState(false);

  const toggle = (setter: (update: (value: boolean) => boolean) => void) => {
    LayoutAnimation.configureNext(LayoutAnimation.Presets.easeInEaseOut);
    setter((value) => !value);
  };

  return (
    <Card>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 12 }}>
        <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: colors.success + '24', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="medkit" size={15} color={colors.success} />
        </View>
        <T weight="bold" size={16} style={{ flex: 1 }}>
          أدوية اليوم
        </T>
        {doses.length > 0 && (
          <View style={{ paddingHorizontal: 8, height: 22, borderRadius: 11, backgroundColor: colors.success + '24', justifyContent: 'center' }}>
            <T weight="bold" size={12} color={colors.success}>
              {toArabicDigits(takenCount)} من {toArabicDigits(doses.length)}
            </T>
          </View>
        )}
      </View>

      {doses.length === 0 ? (
        <View style={{ minHeight: 60, justifyContent: 'center' }}>
          <T size={13} color={colors.textSecondary}>
            لا توجد أدوية مجدولة في هذا اليوم
          </T>
        </View>
      ) : !isToday ? (
        // يوم آخر: سجل (الماضي) أو جدول للعلم فقط (المستقبل) بلا أزرار.
        <View style={{ gap: 8 }}>
          {[...doses]
            .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime())
            .map((item) => (
              <DoseRow key={item.id} item={item} now={now} onPress={() => router.push({ pathname: '/medication/[name]', params: { name: item.title } })} />
            ))}
        </View>
      ) : (
        <View style={{ gap: 12 }}>
          {groups.dueNow.length > 0 ? (
            <View style={{ gap: 8 }}>
              <GroupHeader title="الآن" icon="notifications" tint={colors.alert} count={groups.dueNow.length} />
              {groups.dueNow.map((item) => (
                <DueDoseCard key={item.id} item={item} now={now} onMore={() => setSheetItem(item)} />
              ))}
            </View>
          ) : (
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.success + '14' }}>
              <Ionicons name="checkmark-done-circle" size={22} color={colors.success} />
              <T size={13} weight="semibold" style={{ flex: 1 }}>
                {groups.upcoming.length > 0
                  ? `لا جرعات مستحقة الآن. القادمة الساعة ${formatTime(new Date(groups.upcoming[0].time))}.`
                  : 'أنجزت جرعات اليوم كلها، أحسنت!'}
              </T>
            </View>
          )}

          {groups.upcoming.length > 0 && (
            <CollapsibleGroup
              title="لاحقاً اليوم"
              icon="time-outline"
              tint={colors.warning}
              count={groups.upcoming.length}
              hint={`أول جرعة الساعة ${formatTime(new Date(groups.upcoming[0].time))}`}
              expanded={showUpcoming}
              onToggle={() => toggle(setShowUpcoming)}
            >
              {groups.upcoming.map((item) => (
                <DoseRow key={item.id} item={item} now={now} onPress={() => router.push({ pathname: '/medication/[name]', params: { name: item.title } })} />
              ))}
              <T size={11} color={colors.textSecondary}>
                تظهر أزرار كل جرعة عند حلول موعدها.
              </T>
            </CollapsibleGroup>
          )}

          {groups.done.length > 0 && (
            <CollapsibleGroup title="المنجزة" icon="checkmark-circle-outline" tint={colors.success} count={groups.done.length} expanded={showDone} onToggle={() => toggle(setShowDone)}>
              {groups.done.map((item) => (
                <DoseRow key={item.id} item={item} now={now} onPress={() => router.push({ pathname: '/medication/[name]', params: { name: item.title } })} />
              ))}
            </CollapsibleGroup>
          )}
        </View>
      )}

      <DoseActionSheet item={sheetItem} visible={!!sheetItem} onClose={() => setSheetItem(null)} />
    </Card>
  );
}

function GroupHeader({ title, icon, tint, count }: { title: string; icon: IconName; tint: string; count: number }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
      <Ionicons name={icon} size={14} color={tint} />
      <T weight="bold" size={13} color={tint}>
        {title}
      </T>
      <T weight="bold" size={12} color={tint}>
        ({toArabicDigits(count)})
      </T>
    </View>
  );
}

/** مجموعة مطوية بعنوان وعدّاد؛ تُفتح بلمسة للاطّلاع. */
function CollapsibleGroup({ title, icon, tint, count, hint, expanded, onToggle, children }: { title: string; icon: IconName; tint: string; count: number; hint?: string; expanded: boolean; onToggle: () => void; children: ReactNode }) {
  const colors = useColors();
  return (
    <View style={{ gap: 8 }}>
      <Pressable
        onPress={onToggle}
        accessibilityRole="button"
        accessibilityState={{ expanded }}
        accessibilityLabel={`${title}، ${toArabicDigits(count)}${hint ? `، ${hint}` : ''}`}
        style={({ pressed }) => ({ minHeight: metrics.minTouch, flexDirection: 'row', alignItems: 'center', gap: 8, paddingHorizontal: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.field, opacity: pressed ? 0.8 : 1 })}
      >
        <Ionicons name={icon} size={16} color={tint} />
        <T weight="semibold" size={14}>
          {title}
        </T>
        <View style={{ paddingHorizontal: 7, height: 20, borderRadius: 10, backgroundColor: tint + '24', justifyContent: 'center' }}>
          <T weight="bold" size={11} color={tint}>
            {toArabicDigits(count)}
          </T>
        </View>
        {!!hint && !expanded && (
          <T size={12} color={colors.textSecondary} numberOfLines={1} style={{ flex: 1 }}>
            {hint}
          </T>
        )}
        {!hint || expanded ? <View style={{ flex: 1 }} /> : null}
        <Ionicons name={expanded ? 'chevron-up' : 'chevron-down'} size={16} color={colors.textSecondary} />
      </Pressable>
      {expanded && <View style={{ gap: 8 }}>{children}</View>}
    </View>
  );
}

/**
 * بطاقة جرعة يجب أخذها الآن: اسم ووقت وشارة التأخر، وزرّا «أخذت الدواء» و«خيارات» (تأجيل، تخطّي،
 * نفد المخزون، أوقفه الطبيب). النقر على البطاقة يفتح الخيارات أيضاً.
 */
function DueDoseCard({ item, now, onMore }: { item: ReminderItem; now: number; onMore: () => void }) {
  const colors = useColors();
  const { snapshot, markTaken } = useStore();
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const time = new Date(item.time);
  const overdue = isDoseOverdue(item, now);
  const lateMinutes = Math.max(0, Math.round((now - time.getTime()) / 60000));
  const lateText = lateMinutes < 60 ? `${toArabicDigits(lateMinutes)} د` : `${toArabicDigits(Math.floor(lateMinutes / 60))} س`;
  const tint = overdue ? colors.alert : colors.success;

  return (
    <Pressable
      onPress={onMore}
      accessibilityRole="button"
      accessibilityHint="يفتح خيارات الجرعة"
      style={({ pressed }) => ({ padding: 12, borderRadius: 16, backgroundColor: colors.field, borderWidth: 1.5, borderColor: tint + '66', gap: 10, opacity: pressed ? 0.9 : 1 })}
    >
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        {medication ? <PillIcon shape={medication.shape} color={medication.color} size={44} /> : <Ionicons name="medical" size={24} color={tint} />}
        <View style={{ flex: 1, gap: 2 }}>
          <T weight="bold" size={16} numberOfLines={1}>
            {item.title}
          </T>
          {!!item.detail && (
            <T size={12} color={colors.textSecondary} numberOfLines={1}>
              {item.detail}
            </T>
          )}
        </View>
        <View style={{ alignItems: 'flex-end', gap: 4 }}>
          <T weight="bold" size={15}>
            {formatTime(time)}
          </T>
          <View style={{ paddingHorizontal: 8, height: 20, borderRadius: 10, backgroundColor: tint + '22', justifyContent: 'center' }}>
            <T weight="bold" size={11} color={tint}>
              {overdue ? `متأخرة ${lateText}` : 'حان وقتها'}
            </T>
          </View>
        </View>
      </View>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <PrimaryButton title="أخذت الدواء" icon="checkmark" height={metrics.buttonHeight} onPress={() => markTaken(item.id)} style={{ flex: 1.4 }} />
        <Pressable
          onPress={onMore}
          accessibilityRole="button"
          accessibilityLabel="خيارات أخرى: تأجيل، تخطّي، نفد المخزون، أوقفه الطبيب"
          style={({ pressed }) => ({ flex: 1, height: metrics.buttonHeight, borderRadius: metrics.innerRadius, backgroundColor: colors.warning + '24', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, opacity: pressed ? 0.8 : 1 })}
        >
          <Ionicons name="ellipsis-horizontal-circle" size={18} color={colors.warning} />
          <T weight="bold" size={14} color={colors.warning}>
            خيارات
          </T>
        </Pressable>
      </View>
    </Pressable>
  );
}

/** صف جرعة للعلم أو للسجل (بلا أزرار): الحالة، الاسم، الوقت. */
function DoseRow({ item, now, onPress }: { item: ReminderItem; now: number; onPress: () => void }) {
  const colors = useColors();
  const time = new Date(item.time);
  const period = dayPeriod(time);
  const title = doseStatusTitle(item, now);
  const tint =
    item.status === 'taken'
      ? colors.success
      : item.status === 'skipped'
        ? item.skipReason === 'stoppedByDoctor'
          ? colors.alert
          : colors.textSecondary
        : isDoseOverdue(item, now)
          ? colors.alert
          : colors.warning;
  const icon: IconName =
    item.status === 'taken'
      ? 'checkmark-circle'
      : item.status === 'skipped'
        ? item.skipReason === 'stoppedByDoctor'
          ? 'hand-left'
          : item.skipReason === 'outOfStock'
            ? 'cube'
            : 'remove-circle'
        : isDoseOverdue(item, now)
          ? 'alert-circle'
          : 'time-outline';
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={`${item.title}، ${formatTime(time)}، ${title}`}
      accessibilityHint="يفتح تفاصيل الدواء"
      style={({ pressed }) => ({ minHeight: 56, flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 12, borderRadius: 14, backgroundColor: colors.field, opacity: item.status === 'pending' ? (pressed ? 0.8 : 1) : 0.75 })}
    >
      <View style={{ width: 34, height: 34, borderRadius: 17, backgroundColor: tint + '1F', alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={18} color={tint} />
      </View>
      <View style={{ flex: 1, gap: 1 }}>
        <T weight="semibold" size={14} numberOfLines={1} style={{ textDecorationLine: item.status === 'skipped' ? 'line-through' : 'none' }}>
          {item.title}
        </T>
        <T size={11} color={tint} numberOfLines={1}>
          {title}
          {item.detail ? ` • ${item.detail}` : ''}
        </T>
      </View>
      <View style={{ alignItems: 'flex-end', gap: 2 }}>
        <T weight="bold" size={14}>
          {formatTime(time)}
        </T>
        <Ionicons name={periodIcons[period]} size={12} color={colors.warning} accessibilityLabel={periodTitles[period]} />
      </View>
    </Pressable>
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
