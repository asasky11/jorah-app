import { Alert, Platform, Pressable, View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import { metrics, useColors } from '@/theme';

/**
 * خياران جنباً إلى جنب عند نفاد العلبة أو قربه: «إعادة الصرف» (تعبئة كاملة) أو «انتهى العلاج»
 * (StockChoiceRow في MedicationsView.swift). يُستخدم في قائمة الأدوية وشاشة التنبيهات وتفاصيل الدواء.
 */
export function StockChoiceRow({ onRefill, onFinish }: { onRefill: () => void; onFinish: () => void }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', gap: 8 }}>
      <Choice title="إعادة الصرف" icon="refresh" tint={colors.success} filled onPress={onRefill} />
      <Choice title="انتهى العلاج" icon="ribbon-outline" tint={colors.textPrimary} onPress={onFinish} />
    </View>
  );
}

function Choice({ title, icon, tint, filled, onPress }: { title: string; icon: 'refresh' | 'ribbon-outline'; tint: string; filled?: boolean; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      style={({ pressed }) => ({
        flex: 1,
        height: 40,
        borderRadius: metrics.innerRadius,
        backgroundColor: filled ? tint : colors.field,
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'center',
        gap: 6,
        opacity: pressed ? 0.8 : 1,
      })}
    >
      <Ionicons name={icon} size={15} color={filled ? '#fff' : tint} />
      <T size={13} weight="semibold" color={filled ? '#fff' : tint} numberOfLines={1}>
        {title}
      </T>
    </Pressable>
  );
}

/**
 * تأكيد «انتهى العلاج» لدواء بالاسم (finishCourseConfirmation في iOS):
 * عند التأكيد تُحذف جرعاته المعلّقة ويتوقف تذكير إعادة الصرف ويبقى سجله.
 */
export function confirmFinishCourse(name: string, onConfirm: () => void) {
  const title = 'انتهى العلاج؟';
  const message = `لن تُجدول جرعات جديدة لـ${name} ولن نذكّرك بإعادة صرفه، وتُحذف جرعاته المعلّقة. يبقى الدواء وسجله في القائمة، ويمكنك استئنافه أو إعادة صرفه لاحقاً.`;
  if (Platform.OS === 'web') {
    if (window.confirm(`${title}\n${message}`)) onConfirm();
    return;
  }
  Alert.alert(title, message, [
    { text: 'انتهى العلاج', onPress: onConfirm },
    { text: 'تراجع', style: 'cancel' },
  ]);
}
