import { useState, type ReactNode } from 'react';
import { Modal, Pressable, ScrollView, View } from 'react-native';

import { MonthGrid, addMonths, monthTitle, startOfMonth } from '@/components/calendar/MonthGrid';
import { Chip, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { formatTime } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/** صف بعنوان على جهة وعنصر تحكم على الجهة الأخرى (FormRow في iOS). */
export function FormRow({ icon, title, children, onPress }: { icon: IconName; title: string; children: ReactNode; onPress?: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} disabled={!onPress} accessibilityRole={onPress ? 'button' : undefined} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T style={{ flex: 1 }}>{title}</T>
      {children}
    </Pressable>
  );
}

/** قيمة في كبسولة على الطرف الآخر من الصف. */
function ValuePill({ text, tint }: { text: string; tint: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 12, height: 34, borderRadius: 17, backgroundColor: colors.field }}>
      <T weight="semibold" size={14} color={tint}>
        {text}
      </T>
      <Ionicons name="chevron-back" size={13} color={colors.textSecondary} />
    </View>
  );
}

/** نافذة سفلية مركزية بعنوان وزر إغلاق. */
export function PickerSheet({ visible, title, onClose, children }: { visible: boolean; title: string; onClose: () => void; children: ReactNode }) {
  const colors = useColors();
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onClose}>
      <Pressable onPress={onClose} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin }}>
        <Pressable onPress={() => {}} style={{ direction: 'rtl', backgroundColor: colors.background, borderRadius: metrics.cardRadius, padding: metrics.cardPadding, gap: 12 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
            <Pressable onPress={onClose} accessibilityLabel="إغلاق" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center', marginStart: -8 }}>
              <Ionicons name="close" size={24} color={colors.textSecondary} />
            </Pressable>
            <T weight="bold" size={17} style={{ flex: 1 }}>
              {title}
            </T>
          </View>
          {children}
        </Pressable>
      </Pressable>
    </Modal>
  );
}

/**
 * صفّا التاريخ والوقت لنموذج الموعد: كل صف يفتح منتقياً داخل التطبيق
 * (شبكة شهر للتاريخ، وساعات ودقائق للوقت) دون مكتبات إضافية.
 */
export function DateTimeRows({ value, onChange, minDate }: { value: Date; onChange: (date: Date) => void; minDate?: Date }) {
  const colors = useColors();
  const [picking, setPicking] = useState<'date' | 'time' | null>(null);
  const [month, setMonth] = useState(() => startOfMonth(value));
  const [hour, setHour] = useState(value.getHours());
  const [minute, setMinute] = useState(value.getMinutes());

  const openDate = () => {
    setMonth(startOfMonth(value));
    setPicking('date');
  };
  const openTime = () => {
    setHour(value.getHours());
    setMinute(value.getMinutes());
    setPicking('time');
  };
  const applyDate = (date: Date) => {
    const next = new Date(value);
    next.setFullYear(date.getFullYear(), date.getMonth(), date.getDate());
    onChange(next);
    setPicking(null);
  };
  const applyTime = () => {
    const next = new Date(value);
    next.setHours(hour, minute, 0, 0);
    onChange(next);
    setPicking(null);
  };
  const preview = new Date(value);
  preview.setHours(hour, minute, 0, 0);

  return (
    <>
      <FormRow icon="calendar-outline" title="التاريخ" onPress={openDate}>
        <ValuePill text={value.toLocaleDateString('ar', { weekday: 'short', day: 'numeric', month: 'long', year: 'numeric' })} tint={colors.textPrimary} />
      </FormRow>
      <View style={{ height: 1, backgroundColor: colors.separator, marginVertical: 4 }} />
      <FormRow icon="time-outline" title="الوقت" onPress={openTime}>
        <ValuePill text={formatTime(value)} tint={colors.textPrimary} />
      </FormRow>

      <PickerSheet visible={picking === 'date'} title="اختر التاريخ" onClose={() => setPicking(null)}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <Pressable onPress={() => setMonth((m) => addMonths(m, -1))} accessibilityLabel="الشهر السابق" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="chevron-forward" size={22} color={colors.textPrimary} />
          </Pressable>
          <T weight="bold" center style={{ flex: 1 }}>
            {monthTitle(month)}
          </T>
          <Pressable onPress={() => setMonth((m) => addMonths(m, 1))} accessibilityLabel="الشهر التالي" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="chevron-back" size={22} color={colors.textPrimary} />
          </Pressable>
        </View>
        <MonthGrid month={month} selected={value} onSelect={applyDate} minDate={minDate} />
      </PickerSheet>

      <PickerSheet visible={picking === 'time'} title="اختر الوقت" onClose={() => setPicking(null)}>
        <T weight="bold" size={28} center color={colors.appointment}>
          {formatTime(preview)}
        </T>
        <T size={12} color={colors.textSecondary}>
          الساعة
        </T>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 6, paddingVertical: 2 }}>
          {Array.from({ length: 24 }, (_, h) => (
            <Chip key={h} title={hourLabel(h)} selected={hour === h} onPress={() => setHour(h)} tint={colors.appointment} />
          ))}
        </ScrollView>
        <T size={12} color={colors.textSecondary}>
          الدقائق
        </T>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 6, paddingVertical: 2 }}>
          {Array.from({ length: 12 }, (_, i) => i * 5).map((m) => (
            <Chip key={m} title={String(m).padStart(2, '0')} selected={minute === m} onPress={() => setMinute(m)} tint={colors.appointment} />
          ))}
        </ScrollView>
        <PrimaryButton title="تأكيد الوقت" icon="checkmark" tint={colors.appointment} onPress={applyTime} height={48} />
      </PickerSheet>
    </>
  );
}

function hourLabel(hour: number): string {
  const d = new Date();
  d.setHours(hour, 0, 0, 0);
  return d.toLocaleTimeString('ar', { hour: 'numeric', hour12: true });
}
