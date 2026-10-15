import { Pressable, View } from 'react-native';

import { T } from '@/components/ui';
import { isSameDay, type ReminderType } from '@/lib/model';
import { useColors } from '@/theme';

export const startOfMonth = (date: Date) => new Date(date.getFullYear(), date.getMonth(), 1);
export const addMonths = (date: Date, delta: number) => new Date(date.getFullYear(), date.getMonth() + delta, 1);
export const isSameMonth = (a: Date, b: Date) => a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth();

/** أيام الأسبوع من السبت (getDay: الأحد = 0 … السبت = 6). */
const orderedWeekdays = [6, 0, 1, 2, 3, 4, 5];
const weekdaySymbols = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

/** 42 خلية تبدأ من السبت الذي يسبق أول الشهر أو يوافقه. */
export function monthCells(month: Date): Date[] {
  const first = startOfMonth(month);
  const leading = (first.getDay() + 1) % 7;
  return Array.from({ length: 42 }, (_, index) => {
    const d = new Date(first);
    d.setDate(first.getDate() - leading + index);
    return d;
  });
}

/**
 * شبكة الشهر الميلادي: ترويسة أيام الأسبوع من السبت، ثم 6 صفوف × 7 أيام بنقاط الأحداث
 * (أخضر أدوية، أزرق مواعيد). تُستخدم في شاشة التقويم ومنتقي تاريخ الموعد.
 */
export function MonthGrid({
  month,
  selected,
  onSelect,
  eventTypesByDay,
  allows = () => true,
  minDate,
}: {
  month: Date;
  selected: Date;
  onSelect: (date: Date) => void;
  eventTypesByDay?: Map<string, Set<ReminderType>>;
  allows?: (type: ReminderType) => boolean;
  /** الأيام السابقة له معطّلة. */
  minDate?: Date;
}) {
  const colors = useColors();
  const today = new Date();
  const cells = monthCells(month);
  const minStart = minDate ? new Date(minDate.getFullYear(), minDate.getMonth(), minDate.getDate()).getTime() : null;

  return (
    <View style={{ gap: 8 }}>
      <View style={{ flexDirection: 'row', gap: 4 }}>
        {orderedWeekdays.map((weekday) => (
          <T key={weekday} weight="semibold" size={12} color={weekday === 5 ? colors.success : colors.textSecondary} center style={{ flex: 1 }}>
            {weekdaySymbols[weekday]}
          </T>
        ))}
      </View>
      {Array.from({ length: 6 }, (_, row) => (
        <View key={row} style={{ flexDirection: 'row', gap: 4 }}>
          {cells.slice(row * 7, row * 7 + 7).map((date) => {
            const types = eventTypesByDay?.get(date.toDateString());
            const hasMedication = Boolean(types?.has('medication')) && allows('medication');
            const hasAppointment = Boolean(types?.has('appointment')) && allows('appointment');
            const isSelected = isSameDay(date, selected);
            const isToday = isSameDay(date, today);
            const inMonth = isSameMonth(date, month);
            const disabled = minStart != null && date.getTime() < minStart;
            const textColor = isSelected ? '#fff' : disabled ? colors.textSecondary + '55' : inMonth ? colors.textPrimary : colors.textSecondary + '73';
            return (
              <Pressable
                key={date.toDateString()}
                disabled={disabled}
                onPress={() => onSelect(date)}
                accessibilityRole="button"
                accessibilityState={{ selected: isSelected, disabled }}
                accessibilityLabel={date.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })}
                style={{
                  flex: 1,
                  height: 46,
                  borderRadius: 12,
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 4,
                  backgroundColor: isSelected ? colors.primary : 'transparent',
                  borderWidth: isToday && !isSelected ? 1.5 : 0,
                  borderColor: colors.success,
                }}
              >
                <T weight={isSelected || isToday ? 'bold' : 'semibold'} size={15} color={textColor} center>
                  {date.getDate()}
                </T>
                <View style={{ flexDirection: 'row', gap: 3, height: 5 }}>
                  <View style={{ width: 5, height: 5, borderRadius: 3, backgroundColor: hasMedication ? (isSelected ? '#fff' : colors.success) : 'transparent' }} />
                  <View style={{ width: 5, height: 5, borderRadius: 3, backgroundColor: hasAppointment ? (isSelected ? '#fff' : colors.appointment) : 'transparent' }} />
                </View>
              </Pressable>
            );
          })}
        </View>
      ))}
    </View>
  );
}

/** اسم الشهر والسنة بالميلادي. */
export function monthTitle(month: Date): string {
  return month.toLocaleDateString('ar', { month: 'long', year: 'numeric' });
}

/** الشهر الهجري المقابل (أم القرى) إن دعمه الجهاز، وإلا سلسلة فارغة. */
export function hijriMonthTitle(month: Date): string {
  try {
    return new Intl.DateTimeFormat('ar-SA-u-ca-islamic-umalqura', { month: 'long', year: 'numeric' }).format(month);
  } catch {
    return '';
  }
}
