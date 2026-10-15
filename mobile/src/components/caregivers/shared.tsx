import type { ReactNode } from 'react';
import { Pressable, Switch, View } from 'react-native';

import { Ionicons, T, type IconName } from '@/components/ui';
import type { CaregiverRelation, CaregiverRole, CaregiverStatus } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/** الحرف الأول في دائرة؛ النشط بالأخضر وبانتظار القبول بالخردلي. */
export function CaregiverAvatar({ initial, isActive, size = 44 }: { initial: string; isActive: boolean; size?: number }) {
  const colors = useColors();
  return (
    <View style={{ width: size, height: size, borderRadius: size / 2, backgroundColor: isActive ? colors.success : colors.warning, alignItems: 'center', justifyContent: 'center' }}>
      <T weight="bold" size={size * 0.42} color="#fff" center>
        {initial || '؟'}
      </T>
    </View>
  );
}

/** شارة الحالة: نشط / بانتظار القبول. */
export function CaregiverStatusChip({ status }: { status: CaregiverStatus }) {
  const colors = useColors();
  const isActive = status === 'active';
  const tint = isActive ? colors.success : colors.warning;
  return (
    <View style={{ paddingHorizontal: 8, paddingVertical: 4, borderRadius: 999, backgroundColor: tint + '24' }}>
      <T weight="bold" size={11} color={tint}>
        {isActive ? 'نشط' : 'بانتظار القبول'}
      </T>
    </View>
  );
}

export const relationIcons: Record<CaregiverRelation, IconName> = {
  parent: 'people-outline',
  son: 'person-outline',
  daughter: 'person-outline',
  spouse: 'heart',
  brother: 'people-outline',
  sister: 'people-outline',
  professional: 'medkit-outline',
  relative: 'person-outline',
};

export const roleIcons: Record<CaregiverRole, IconName> = { viewOnly: 'eye-outline', editor: 'create-outline' };

/** مربع إحصائي صغير (StatTile). */
export function StatTile({ value, title, tint }: { value: string; title: string; tint: string }) {
  const colors = useColors();
  return (
    <View style={{ flex: 1, height: 64, borderRadius: 12, backgroundColor: tint + '14', alignItems: 'center', justifyContent: 'center', gap: 2 }}>
      <T weight="bold" size={18} color={tint} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </T>
      <T size={11} color={colors.textSecondary}>
        {title}
      </T>
    </View>
  );
}

/** مفتاح تبديل بأيقونة ملونة وعنوان (NotificationToggle / Toggle rows). */
export function ToggleRow({ title, detail, icon, tint, value, onChange, disabled }: { title: string; detail?: string; icon?: IconName; tint?: string; value: boolean; onChange: (value: boolean) => void; disabled?: boolean }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      {icon && <Ionicons name={icon} size={20} color={tint ?? colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />}
      <View style={{ flex: 1, gap: 2 }}>
        <T size={14} weight={detail ? 'semibold' : 'regular'}>
          {title}
        </T>
        {detail ? (
          <T size={12} color={colors.textSecondary}>
            {detail}
          </T>
        ) : null}
      </View>
      <Switch value={value} onValueChange={onChange} disabled={disabled} trackColor={{ true: colors.success, false: colors.separator }} thumbColor="#fff" />
    </View>
  );
}

/** صف قابل للضغط بخلفية خفيفة وسهم في الطرف (PartnerRow وأشباهه). */
export function RowButton({ children, onPress, accessibilityHint, border }: { children: ReactNode; onPress: () => void; accessibilityHint?: string; border?: string }) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityHint={accessibilityHint}
      onPress={onPress}
      style={({ pressed }) => ({
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        padding: 12,
        borderRadius: metrics.innerRadius,
        backgroundColor: colors.field,
        opacity: pressed ? 0.8 : 1,
        borderWidth: border ? 1.5 : 0,
        borderColor: border,
      })}
    >
      {children}
      <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
    </Pressable>
  );
}

/** صف معلومة بأيقونة وعنوان وقيمة في الطرف (FormRow). */
export function InfoRow({ icon, title, value, tint }: { icon: IconName; title: string; value: string; tint?: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={20} color={tint ?? colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T size={14} style={{ flex: 1 }}>
        {title}
      </T>
      <T size={14} color={colors.textSecondary}>
        {value}
      </T>
    </View>
  );
}

/** بطاقة حالة كبيرة: أيقونة في دائرة ملونة، عنوان وتفصيل (SyncStatusCard / StatusCard). */
export function StatusBanner({ icon, title, detail, tint, trailing }: { icon: IconName; title: string; detail: string; tint: string; trailing?: ReactNode }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
      <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={24} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 3 }}>
        <T weight="bold" size={16}>
          {title}
        </T>
        <T size={13} color={colors.textSecondary}>
          {detail}
        </T>
      </View>
      {trailing}
    </View>
  );
}

/** تنبيه خطأ مضمّن بأيقونة. */
export function InlineError({ message }: { message: string | null }) {
  const colors = useColors();
  if (!message) return null;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 6 }}>
      <Ionicons name="alert-circle-outline" size={16} color={colors.alert} style={{ marginTop: 2 }} />
      <T size={13} color={colors.alert} style={{ flex: 1 }}>
        {message}
      </T>
    </View>
  );
}
