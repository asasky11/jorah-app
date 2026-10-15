import { router } from 'expo-router';
import { useMemo } from 'react';
import { Pressable, View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import { useInsights } from '@/lib/insights';
import { alertFeed, alertUrgentCount } from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { useColors } from '@/theme';

/** زر الجرس في الشاشة الرئيسية: شارة بعدد التنبيهات العاجلة ورسائل المساعد غير المقروءة، يفتح شاشة التنبيهات. */
export function AlertsBell({ size = 44 }: { size?: number }) {
  const colors = useColors();
  const { snapshot } = useStore();
  const { unreadCount } = useInsights();
  const now = useNow();
  const urgent = useMemo(() => alertUrgentCount(alertFeed(snapshot, new Date(now))), [snapshot, now]);
  const count = urgent + unreadCount;

  return (
    <Pressable
      onPress={() => router.push('/alerts')}
      accessibilityRole="button"
      accessibilityLabel={count > 0 ? `التنبيهات، ${count} تنبيهات` : 'التنبيهات'}
      style={({ pressed }) => ({
        width: size,
        height: size,
        borderRadius: size / 2,
        backgroundColor: colors.field,
        alignItems: 'center',
        justifyContent: 'center',
        opacity: pressed ? 0.7 : 1,
      })}
    >
      <Ionicons name={count > 0 ? 'notifications' : 'notifications-outline'} size={22} color={colors.textPrimary} />
      {count > 0 && (
        <View
          style={{
            position: 'absolute',
            top: 4,
            end: 4,
            minWidth: 18,
            height: 18,
            paddingHorizontal: 4,
            borderRadius: 9,
            backgroundColor: urgent > 0 ? colors.alert : colors.warning,
            borderWidth: 1.5,
            borderColor: colors.background,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <T weight="bold" size={10} color="#fff" center>
            {count > 99 ? '99+' : count}
          </T>
        </View>
      )}
    </Pressable>
  );
}
