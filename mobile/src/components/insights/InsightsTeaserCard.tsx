import { router } from 'expo-router';
import { Pressable, View } from 'react-native';

import { severityTint } from '@/components/insights/InsightCard';
import { Card, Ionicons, T } from '@/components/ui';
import { useInsights } from '@/lib/insights';
import { useColors } from '@/theme';

/** بطاقة مختصرة للشاشة الرئيسية: أهم نمط مكتشف مع زر يفتح مساعد الرعاية الذكي. */
export function InsightsTeaserCard() {
  const colors = useColors();
  const { report } = useInsights();
  const top = report.insights[0];
  const tint = top ? severityTint(top.severity, colors) : colors.success;

  return (
    <Pressable onPress={() => router.push('/insights')} accessibilityRole="button" accessibilityLabel="فتح مساعد الرعاية الذكي">
      {({ pressed }) => (
        <Card style={{ opacity: pressed ? 0.85 : 1 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="sparkles" size={20} color="#fff" />
              {top && (
                <View style={{ position: 'absolute', top: -2, end: -2, width: 14, height: 14, borderRadius: 7, backgroundColor: tint, borderWidth: 2, borderColor: colors.background }} />
              )}
            </View>
            <View style={{ flex: 1, gap: 2 }}>
              <T size={12} color={colors.textSecondary}>
                مساعد الرعاية الذكي
              </T>
              <T weight="semibold" size={15} numberOfLines={2}>
                {top ? top.title : 'لا أنماط تستدعي الانتباه'}
              </T>
              {top ? (
                <T size={12} color={colors.textSecondary} numberOfLines={2}>
                  {top.detail}
                </T>
              ) : (
                <T size={12} color={colors.textSecondary} numberOfLines={2}>
                  سأواصل المتابعة وأنبّهك عند ظهور تأخر متكرر أو خروج غير معتاد.
                </T>
              )}
            </View>
            <View style={{ alignItems: 'center', gap: 2 }}>
              {report.insights.length > 1 && (
                <View style={{ paddingHorizontal: 7, paddingVertical: 2, borderRadius: 9, backgroundColor: colors.warning + '24' }}>
                  <T weight="bold" size={11} color={colors.warning}>
                    +{report.insights.length - 1}
                  </T>
                </View>
              )}
              <Ionicons name="chevron-back" size={18} color={colors.textSecondary} />
            </View>
          </View>
        </Card>
      )}
    </Pressable>
  );
}
