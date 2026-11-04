import Ionicons from '@expo/vector-icons/Ionicons';
import * as Haptics from 'expo-haptics';
import type { ComponentProps, ReactNode } from 'react';
import {
  ActivityIndicator,
  Platform,
  Pressable,
  Text,
  TextInput,
  View,
  type StyleProp,
  type TextInputProps,
  type TextProps,
  type TextStyle,
  type ViewStyle,
} from 'react-native';
import Svg, { Circle } from 'react-native-svg';

import { fonts, metrics, pillColors, useColors } from '@/theme';

export type IconName = ComponentProps<typeof Ionicons>['name'];

/**
 * نص عربي بخط Cairo. لا نحدد `textAlign` إلا للتوسيط: الجذر مضبوط على `direction: 'rtl'`
 * فتكون البداية يميناً على أندرويد والويب (أندرويد يقلب left/right في RTL فلا نستخدمهما).
 */
export function T({
  style,
  weight = 'regular',
  size = 15,
  color,
  center,
  ...props
}: TextProps & { weight?: keyof typeof fonts; size?: number; color?: string; center?: boolean }) {
  const colors = useColors();
  return (
    <Text
      {...props}
      style={[
        {
          fontFamily: fonts[weight],
          fontSize: size,
          color: color ?? colors.textPrimary,
          ...(center ? { textAlign: 'center' as const } : null),
        },
        style,
      ]}
    />
  );
}

export function Card({ children, style }: { children: ReactNode; style?: StyleProp<ViewStyle> }) {
  const colors = useColors();
  return (
    <View
      style={[
        {
          backgroundColor: colors.card,
          borderRadius: metrics.cardRadius,
          padding: metrics.cardPadding,
          borderWidth: 1,
          borderColor: colors.cardBorder,
          shadowColor: '#000',
          shadowOpacity: 0.08,
          shadowRadius: 12,
          shadowOffset: { width: 0, height: 4 },
          elevation: 2,
        },
        style,
      ]}
    >
      {children}
    </View>
  );
}

/** ترويسة بطاقة بأيقونة ملونة في دائرة. */
export function CardHeader({ title, icon, tint, trailing }: { title: string; icon: IconName; tint: string; trailing?: ReactNode }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 12 }}>
      <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: tint + '24', alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={15} color={tint} />
      </View>
      <T weight="bold" size={16} style={{ flex: 1 }}>
        {title}
      </T>
      {trailing}
    </View>
  );
}

export function PrimaryButton({
  title,
  icon,
  onPress,
  tint,
  disabled,
  loading,
  height = 52,
  style,
}: {
  title: string;
  icon?: IconName;
  onPress: () => void;
  tint?: string;
  disabled?: boolean;
  loading?: boolean;
  height?: number;
  style?: StyleProp<ViewStyle>;
}) {
  const colors = useColors();
  const background = tint ?? colors.success;
  return (
    <Pressable
      accessibilityRole="button"
      disabled={disabled || loading}
      onPress={() => {
        if (Platform.OS !== 'web') Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
        onPress();
      }}
      style={({ pressed }) => [
        {
          height,
          borderRadius: metrics.innerRadius,
          backgroundColor: background,
          opacity: disabled ? 0.4 : pressed ? 0.85 : 1,
          transform: [{ scale: pressed ? 0.98 : 1 }],
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 8,
          paddingHorizontal: 12,
        },
        style,
      ]}
    >
      {loading ? (
        <ActivityIndicator color="#fff" />
      ) : (
        <>
          {icon && <Ionicons name={icon} size={18} color="#fff" />}
          <T weight="bold" size={16} color="#fff" center>
            {title}
          </T>
        </>
      )}
    </Pressable>
  );
}

export function SecondaryButton({
  title,
  icon,
  onPress,
  height = 48,
  color,
  style,
}: {
  title: string;
  icon?: IconName;
  onPress: () => void;
  height?: number;
  color?: string;
  style?: StyleProp<ViewStyle>;
}) {
  const colors = useColors();
  const tint = color ?? colors.textPrimary;
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onPress}
      style={({ pressed }) => [
        {
          height,
          borderRadius: metrics.innerRadius,
          borderWidth: 1,
          borderColor: colors.separator,
          backgroundColor: pressed ? colors.field : 'transparent',
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 8,
          paddingHorizontal: 12,
        },
        style,
      ]}
    >
      {icon && <Ionicons name={icon} size={18} color={tint} />}
      <T weight="semibold" size={15} color={tint} center>
        {title}
      </T>
    </Pressable>
  );
}

/** حقل نصي بأيقونة؛ `prominent` حقل أطول بخط أكبر للحقول الأساسية التي يكثر فيها الخطأ المطبعي. */
export function Field({ icon, style, prominent, ...props }: TextInputProps & { icon: IconName; style?: StyleProp<TextStyle>; prominent?: boolean }) {
  const colors = useColors();
  return (
    <View
      style={{
        height: prominent ? 58 : 50,
        borderRadius: metrics.innerRadius,
        backgroundColor: colors.field,
        flexDirection: 'row',
        alignItems: 'center',
        paddingHorizontal: 14,
        gap: 10,
      }}
    >
      <Ionicons name={icon} size={prominent ? 22 : 20} color={colors.textSecondary} />
      <TextInput
        placeholderTextColor={colors.textSecondary}
        {...props}
        style={[
          { flex: 1, height: '100%', fontFamily: fonts.regular, fontSize: prominent ? 18 : 15, color: colors.textPrimary },
          style,
        ]}
      />
    </View>
  );
}

/** شريحة اختيار (كبسولة) كما في شاشات iOS. */
export function Chip({ title, selected, onPress, tint, icon }: { title: string; selected: boolean; onPress: () => void; tint?: string; icon?: IconName }) {
  const colors = useColors();
  const active = tint ?? colors.success;
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected }}
      onPress={onPress}
      style={{
        minHeight: 38,
        paddingHorizontal: 14,
        borderRadius: 19,
        backgroundColor: selected ? active : colors.field,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 6,
      }}
    >
      {icon && <Ionicons name={icon} size={15} color={selected ? '#fff' : colors.textSecondary} />}
      <T weight="semibold" size={14} color={selected ? '#fff' : colors.textPrimary}>
        {title}
      </T>
    </Pressable>
  );
}

export function Divider() {
  const colors = useColors();
  return <View style={{ height: 1, backgroundColor: colors.separator, marginVertical: 10 }} />;
}

/** حلقة تقدم دائرية (عدد الجرعات المتناولة من إجمالي اليوم). */
export function ProgressRing({ progress, size = 64, stroke = 6, color, children }: { progress: number; size?: number; stroke?: number; color: string; children?: ReactNode }) {
  const colors = useColors();
  const radius = (size - stroke) / 2;
  const circumference = 2 * Math.PI * radius;
  const clamped = Math.min(Math.max(progress, 0), 1);
  return (
    <View style={{ width: size, height: size, alignItems: 'center', justifyContent: 'center' }}>
      <Svg width={size} height={size} style={{ position: 'absolute', transform: [{ rotate: '-90deg' }] }}>
        <Circle cx={size / 2} cy={size / 2} r={radius} stroke={colors.separator} strokeWidth={stroke} fill="none" />
        <Circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          stroke={color}
          strokeWidth={stroke}
          fill="none"
          strokeLinecap="round"
          strokeDasharray={`${circumference} ${circumference}`}
          strokeDashoffset={circumference * (1 - clamped)}
        />
      </Svg>
      {children}
    </View>
  );
}

/** رسم مبسّط لحبة الدواء بشكلها ولونها (round / oval / tablet / capsule). */
export function PillIcon({ shape, color, size = 44 }: { shape: string; color: string; size?: number }) {
  const fill = pillColors[color] ?? pillColors.white;
  const border = 'rgba(0,0,0,0.12)';
  const dims: Record<string, { w: number; h: number; r: number }> = {
    round: { w: 0.62, h: 0.62, r: 0.31 },
    oval: { w: 0.78, h: 0.5, r: 0.25 },
    tablet: { w: 0.7, h: 0.5, r: 0.12 },
    capsule: { w: 0.86, h: 0.38, r: 0.19 },
  };
  const d = dims[shape] ?? dims.round;
  return (
    <View style={{ width: size, height: size, alignItems: 'center', justifyContent: 'center' }}>
      <View
        style={{
          width: size * d.w,
          height: size * d.h,
          borderRadius: size * d.r,
          backgroundColor: fill,
          borderWidth: 1.5,
          borderColor: border,
          overflow: 'hidden',
          flexDirection: 'row',
        }}
      >
        {shape === 'capsule' && <View style={{ flex: 1, backgroundColor: 'rgba(255,255,255,0.55)' }} />}
        {shape === 'capsule' && <View style={{ flex: 1 }} />}
      </View>
    </View>
  );
}

export function EmptyState({ icon, title, detail }: { icon: IconName; title: string; detail: string }) {
  const colors = useColors();
  return (
    <View style={{ alignItems: 'center', paddingVertical: 24, gap: 8 }}>
      <Ionicons name={icon} size={30} color={colors.textSecondary} />
      <T weight="semibold" center>
        {title}
      </T>
      <T size={13} color={colors.textSecondary} center>
        {detail}
      </T>
    </View>
  );
}

export { Ionicons };
