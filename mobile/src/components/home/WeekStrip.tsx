import { useMemo } from 'react';
import { FlatList, Pressable, useWindowDimensions, View } from 'react-native';

import { T } from '@/components/ui';
import { isSameDay } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

const WEEK_RANGE = 8;

/** يحسب يوم السبت الذي يبدأ به الأسبوع المطلوب نسبةً إلى الأسبوع الحالي. */
function weekStart(offset: number): Date {
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  // getDay: الأحد = 0 … السبت = 6، لذا (getDay + 1) % 7 هو عدد الأيام منذ السبت.
  const start = new Date(today);
  start.setDate(today.getDate() - ((today.getDay() + 1) % 7) + offset * 7);
  return start;
}

/**
 * شريط التقويم الأسبوعي (WeekCalendarStrip): السبت إلى الجمعة، تنقّل أسبوعي بالسحب،
 * اليوم المحدد بخلفية أساسية، اليوم الحالي بإطار أخضر، ونقطة لكل يوم فيه أحداث.
 */
export function WeekStrip({ selected, onSelect }: { selected: Date; onSelect: (date: Date) => void }) {
  const { width } = useWindowDimensions();
  const { snapshot } = useStore();
  const offsets = useMemo(() => Array.from({ length: WEEK_RANGE * 2 + 1 }, (_, i) => i - WEEK_RANGE), []);
  const eventDays = useMemo(() => new Set(snapshot.items.map((item) => new Date(item.time).toDateString())), [snapshot.items]);

  return (
    <FlatList
      data={offsets}
      horizontal
      pagingEnabled
      showsHorizontalScrollIndicator={false}
      initialScrollIndex={WEEK_RANGE}
      getItemLayout={(_, index) => ({ length: width, offset: width * index, index })}
      keyExtractor={(offset) => String(offset)}
      style={{ flexGrow: 0 }}
      renderItem={({ item: offset }) => <WeekRow weekStart={weekStart(offset)} width={width} selected={selected} onSelect={onSelect} eventDays={eventDays} />}
    />
  );
}

function WeekRow({ weekStart: start, width, selected, onSelect, eventDays }: { weekStart: Date; width: number; selected: Date; onSelect: (d: Date) => void; eventDays: Set<string> }) {
  const colors = useColors();
  const today = new Date();
  const days = useMemo(
    () =>
      Array.from({ length: 7 }, (_, i) => {
        const d = new Date(start);
        d.setDate(start.getDate() + i);
        return d;
      }),
    [start]
  );
  return (
    <View style={{ width, flexDirection: 'row', justifyContent: 'space-between', paddingHorizontal: metrics.screenMargin - 4, paddingVertical: 8 }}>
      {days.map((d) => {
        const isSelected = isSameDay(d, selected);
        const isToday = isSameDay(d, today);
        const hasEvents = eventDays.has(d.toDateString());
        return (
          <Pressable
            key={d.toDateString()}
            onPress={() => onSelect(d)}
            accessibilityRole="button"
            accessibilityState={{ selected: isSelected }}
            accessibilityLabel={d.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })}
            style={({ pressed }) => ({
              width: 44,
              height: 70,
              borderRadius: metrics.innerRadius,
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              backgroundColor: isSelected ? colors.primary : 'transparent',
              borderWidth: 1.5,
              borderColor: isToday && !isSelected ? colors.success : 'transparent',
              transform: [{ scale: pressed ? 0.95 : 1 }],
            })}
          >
            <T size={11} color={isSelected ? 'rgba(255,255,255,0.85)' : colors.textSecondary} center>
              {d.toLocaleDateString('ar', { weekday: 'short' })}
            </T>
            <T weight={isSelected ? 'bold' : 'semibold'} size={17} color={isSelected ? '#fff' : colors.textPrimary} center>
              {d.toLocaleDateString('ar', { day: 'numeric' })}
            </T>
            <View style={{ width: 5, height: 5, borderRadius: 3, backgroundColor: hasEvents ? (isSelected ? '#fff' : colors.success) : 'transparent' }} />
          </Pressable>
        );
      })}
    </View>
  );
}
