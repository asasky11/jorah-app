import { useState } from 'react';
import { Modal, Pressable, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Ionicons, PrimaryButton, T } from '@/components/ui';
import { minutesLabel, toArabicDigits } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/**
 * منتقي وقت داخل التطبيق (بديل DatePicker في iOS بلا اعتماديات): شبكة ساعات، أزرار الدقائق،
 * وأزرار ± ٥ دقائق للضبط الدقيق. القيمة بالدقائق من منتصف الليل.
 */
export function TimePickerSheet({
  visible,
  title,
  minutes,
  onClose,
  onConfirm,
}: {
  visible: boolean;
  title: string;
  minutes: number;
  onClose: () => void;
  onConfirm: (minutes: number) => void;
}) {
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={onClose}>
      <Pressable style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.35)' }} onPress={onClose} accessibilityLabel="إغلاق" />
      {/* يُعاد تركيب المحتوى مع كل فتح ليبدأ من الوقت الحالي للجرعة. */}
      <SheetBody key={`${visible}-${minutes}`} title={title} minutes={minutes} onClose={onClose} onConfirm={onConfirm} />
    </Modal>
  );
}

function SheetBody({ title, minutes, onClose, onConfirm }: { title: string; minutes: number; onClose: () => void; onConfirm: (minutes: number) => void }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const [value, setValue] = useState(minutes);

  const hour = Math.floor(value / 60);
  const minute = value % 60;
  const setHour = (h: number) => setValue(h * 60 + minute);
  const setMinute = (m: number) => setValue(hour * 60 + m);
  const nudge = (delta: number) => setValue((v) => (v + delta + 1440) % 1440);

  return (
      <View style={{ backgroundColor: colors.background, borderTopStartRadius: 24, borderTopEndRadius: 24, padding: metrics.screenMargin, paddingBottom: insets.bottom + 16, gap: 14, direction: 'rtl' }}>
        <View style={{ flexDirection: 'row', alignItems: 'center' }}>
          <T weight="bold" size={17} style={{ flex: 1 }}>{title}</T>
          <Pressable onPress={onClose} accessibilityLabel="إغلاق" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="close" size={22} color={colors.textSecondary} />
          </Pressable>
        </View>

        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 16 }}>
          <Nudge icon="remove" label="أبكر ٥ دقائق" onPress={() => nudge(-5)} />
          <T weight="bold" size={34} style={{ minWidth: 150 }} center>{minutesLabel(value)}</T>
          <Nudge icon="add" label="أخّر ٥ دقائق" onPress={() => nudge(5)} />
        </View>

        <T size={12} color={colors.textSecondary}>الساعة</T>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 6 }}>
          {Array.from({ length: 24 }, (_, h) => (
            <Pressable
              key={h}
              onPress={() => setHour(h)}
              accessibilityRole="button"
              accessibilityState={{ selected: h === hour }}
              style={{ width: 46, height: 46, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: h === hour ? colors.warning : colors.field }}
            >
              <T weight="bold" color={h === hour ? '#fff' : colors.textPrimary}>{toArabicDigits(h)}</T>
              <T size={9} color={h === hour ? '#fff' : colors.textSecondary}>{h < 12 ? 'ص' : 'م'}</T>
            </Pressable>
          ))}
        </ScrollView>

        <T size={12} color={colors.textSecondary}>الدقائق</T>
        <View style={{ flexDirection: 'row', gap: 8 }}>
          {[0, 15, 30, 45].map((m) => (
            <Pressable
              key={m}
              onPress={() => setMinute(m)}
              accessibilityRole="button"
              accessibilityState={{ selected: m === minute }}
              style={{ flex: 1, height: 44, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: m === minute ? colors.warning : colors.field }}
            >
              <T weight="bold" color={m === minute ? '#fff' : colors.textPrimary}>:{toArabicDigits(String(m).padStart(2, '0'))}</T>
            </Pressable>
          ))}
        </View>

        <PrimaryButton title="تأكيد الوقت" icon="checkmark" tint={colors.warning} onPress={() => onConfirm(value)} />
      </View>
  );
}

function Nudge({ icon, label, onPress }: { icon: 'add' | 'remove'; label: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityLabel={label} style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={22} color={colors.textPrimary} />
    </Pressable>
  );
}
