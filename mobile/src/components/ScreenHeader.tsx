import { router } from 'expo-router';
import type { ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Ionicons, T } from '@/components/ui';
import { metrics, useColors } from '@/theme';

/**
 * رأس شاشة موحّد: زر رجوع (يمين في RTL)، عنوان، وعنصر اختياري في الطرف الآخر.
 * الرؤوس الأصلية مخفية في كل الشاشات، فتستخدم كل شاشة مدفوعة أو نافذة هذا الرأس.
 */
export function ScreenHeader({
  title,
  subtitle,
  onBack,
  backIcon,
  trailing,
  large,
}: {
  title: string;
  subtitle?: string;
  /** افتراضياً يرجع للخلف؛ مرّر null لإخفاء الزر. */
  onBack?: (() => void) | null;
  /** 'close' للنوافذ المنبثقة. */
  backIcon?: 'back' | 'close';
  trailing?: ReactNode;
  large?: boolean;
}) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const showBack = onBack !== null;
  return (
    <View style={{ paddingTop: insets.top + 6, paddingHorizontal: metrics.screenMargin, paddingBottom: 8, gap: 2 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 44 }}>
        {showBack ? (
          <Pressable
            onPress={onBack ?? (() => (router.canGoBack() ? router.back() : router.replace('/')))}
            accessibilityLabel={backIcon === 'close' ? 'إغلاق' : 'رجوع'}
            style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center', marginStart: -8 }}
          >
            <Ionicons name={backIcon === 'close' ? 'close' : 'chevron-forward'} size={26} color={colors.textPrimary} />
          </Pressable>
        ) : null}
        <T weight="bold" size={large ? 26 : 19} style={{ flex: 1 }} numberOfLines={1}>
          {title}
        </T>
        {trailing}
      </View>
      {subtitle ? (
        <T size={14} color={colors.textSecondary}>
          {subtitle}
        </T>
      ) : null}
    </View>
  );
}
