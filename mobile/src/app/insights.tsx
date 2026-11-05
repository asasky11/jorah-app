import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, Pressable, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { AdherenceChart } from '@/components/insights/AdherenceChart';
import { InsightCard } from '@/components/insights/InsightCard';
import { MedicationResponseSummaryCard } from '@/components/medications/MedicationResponseCard';
import { useDoseCheckIns } from '@/lib/doseCheckIn';
import { analyzeMedicationResponse } from '@/lib/medicationResponse';
import { useSupervisor } from '@/lib/agentSupervisor';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Ionicons, PrimaryButton, T } from '@/components/ui';
import { useInsights, weeklyAdherence, type BehaviorInsight, type CareTip, type InsightsReport } from '@/lib/insights';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/**
 * شاشة مساعد الرعاية الذكي (InsightsView في iOS): ملخص الفترة، الاتجاه الأسبوعي، الأنماط المكتشفة
 * مع اعتماد التعديلات، ونصائح يومية لمقدم الرعاية. التحليل يتم على الجهاز فقط.
 */
export default function InsightsScreen() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { snapshot, owner } = useStore();
  const { report, apply, dismiss } = useInsights();
  const now = useNow();
  const points = useMemo(() => weeklyAdherence(snapshot.items, 7, new Date(now)), [snapshot.items, now]);
  const checkIns = useDoseCheckIns(owner);
  const { policy } = useSupervisor();
  const responseReport = useMemo(
    () =>
      analyzeMedicationResponse({
        items: snapshot.items, medications: snapshot.medications, doseCheckIns: checkIns, profile: snapshot.profile, minimumCheckIns: policy.responseMinCheckIns, now: new Date(now),
      }),
    [snapshot.items, snapshot.medications, snapshot.profile, checkIns, policy.responseMinCheckIns, now]
  );
  const actionable = report.insights.filter((i) => i.action);
  const [, setApplied] = useState(0);

  const applyInsight = (insight: BehaviorInsight) => {
    apply(insight);
    setApplied((n) => n + 1);
    if (insight.actionTitle) Alert.alert('تم الاعتماد', `${insight.actionTitle}: طُبّق التعديل وسيظهر أثره في الجدول فوراً.`, [{ text: 'حسناً' }]);
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="مساعد الرعاية الذكي" />
      <ScrollView
        contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 8, gap: metrics.cardSpacing, paddingBottom: actionable.length ? 96 : 32 }}
        showsVerticalScrollIndicator={false}
      >
        <HeaderCard report={report} />
        <TrendCard report={report} points={points} />

        <MedicationResponseSummaryCard report={responseReport} />

        <Card>
          <CardHeader
            title="الأنماط المكتشفة"
            icon="pulse"
            tint={colors.warning}
            trailing={
              report.insights.length > 0 ? (
                <View style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 10, backgroundColor: colors.warning + '24' }}>
                  <T weight="bold" size={11} color={colors.warning}>
                    {report.insights.length}
                  </T>
                </View>
              ) : undefined
            }
          />
          {report.insights.length === 0 ? (
            <View style={{ alignItems: 'center', paddingVertical: 16, gap: 8 }}>
              <Ionicons name="shield-checkmark" size={28} color={colors.success} />
              <T weight="semibold" center>
                لا أنماط تستدعي الانتباه
              </T>
              <T size={13} color={colors.textSecondary} center>
                سأواصل المتابعة وأنبّهك عند ظهور تأخر متكرر أو خروج غير معتاد.
              </T>
            </View>
          ) : (
            <View style={{ gap: 10 }}>
              {report.insights.map((insight) => (
                <InsightCard key={insight.id} insight={insight} onApply={() => applyInsight(insight)} onDismiss={() => dismiss(insight)} />
              ))}
            </View>
          )}
        </Card>

        <TipsCard tips={report.tips} />

        <Pressable onPress={() => router.push('/(tabs)/profile')} accessibilityRole="button">
          {({ pressed }) => (
            <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 12, opacity: pressed ? 0.85 : 1 }}>
              <View style={{ width: 40, height: 40, borderRadius: 12, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="options" size={20} color="#fff" />
              </View>
              <View style={{ flex: 1, gap: 2 }}>
                <T weight="semibold" size={15}>
                  تخصيص يدوي
                </T>
                <T size={12} color={colors.textSecondary}>
                  التنبيهات والمظهر ووضع الرعاية من الإعدادات
                </T>
              </View>
              <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
            </Card>
          )}
        </Pressable>

        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, paddingHorizontal: 12 }}>
          <Ionicons name="lock-closed-outline" size={14} color={colors.textSecondary} />
          <T size={12} color={colors.textSecondary} center style={{ flexShrink: 1 }}>
            يُحلَّل كل شيء على هذا الجهاز فقط، ولا تُرسل أي بيانات صحية إلى الخارج.
          </T>
        </View>
      </ScrollView>

      {actionable.length > 0 && (
        <View style={{ position: 'absolute', bottom: 0, start: 0, end: 0, paddingHorizontal: metrics.screenMargin, paddingTop: 10, paddingBottom: insets.bottom + 10, backgroundColor: colors.background + 'EE' }}>
          <PrimaryButton title={`اعتماد كل التعديلات المقترحة (${actionable.length})`} icon="sparkles" height={54} onPress={() => actionable.forEach(applyInsight)} />
        </View>
      )}
    </View>
  );
}

// MARK: - الترويسة والاتجاه

/** بطاقة الوكيل: أيقونته، وما حلّله، وتذكير بالخصوصية. */
function HeaderCard({ report }: { report: InsightsReport }) {
  const colors = useColors();
  const parts = [`${report.dosesAnalyzed} جرعة`];
  if (report.exitsCount > 0) parts.push(`${report.exitsCount} خروج من النطاق`);
  const insightsText = report.insights.length === 0 ? 'ولا توجد أنماط تستدعي الانتباه الآن.' : `ووجدت ${report.insights.length} أنماط تستحق النظر.`;
  return (
    <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
      <View style={{ width: 56, height: 56, alignItems: 'center', justifyContent: 'center' }}>
        <View style={{ width: 56, height: 56, borderRadius: 28, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="sparkles" size={26} color="#fff" />
        </View>
        <Ionicons name="star" size={14} color={colors.warning} style={{ position: 'absolute', top: 0, end: 0 }} />
      </View>
      <View style={{ flex: 1, gap: 4 }}>
        <T weight="bold" size={16}>
          درستُ آخر {report.periodDays} يوماً
        </T>
        <T size={13} color={colors.textSecondary}>
          حلّلت {parts.join(' و')} {insightsText}
        </T>
      </View>
    </Card>
  );
}

/** مقارنة الالتزام بين الأسبوع الحالي والسابق مع رسم الأيام السبعة. */
function TrendCard({ report, points }: { report: InsightsReport; points: ReturnType<typeof weeklyAdherence> }) {
  const colors = useColors();
  const { adherenceLast7: last7, adherencePrevious7: previous7 } = report;
  const delta = last7 !== null && previous7 !== null ? Math.round((last7 - previous7) * 100) : null;
  return (
    <Card style={{ gap: 14 }}>
      <View style={{ flexDirection: 'row', gap: 12 }}>
        <TrendTile title="هذا الأسبوع" value={last7} tint={colors.success} />
        <TrendTile title="الأسبوع الماضي" value={previous7} tint={colors.appointment} />
        {delta !== null && (
          <View style={{ flex: 1, height: 64, alignItems: 'center', justifyContent: 'center', gap: 2 }}>
            <Ionicons name={delta >= 0 ? 'arrow-up' : 'arrow-down'} size={18} color={delta >= 0 ? colors.success : colors.alert} />
            <T weight="bold" size={16}>
              {delta >= 0 ? '+' : ''}
              {delta}٪
            </T>
            <T size={11} color={colors.textSecondary}>
              التغير
            </T>
          </View>
        )}
      </View>
      <AdherenceChart points={points} />
    </Card>
  );
}

function TrendTile({ title, value, tint }: { title: string; value: number | null; tint: string }) {
  const colors = useColors();
  return (
    <View style={{ flex: 1, height: 64, borderRadius: 14, backgroundColor: tint + '1A', alignItems: 'center', justifyContent: 'center', gap: 2 }}>
      <T weight="bold" size={22} color={tint}>
        {value === null ? '—' : `${Math.round(value * 100)}٪`}
      </T>
      <T size={11} color={colors.textSecondary}>
        {title}
      </T>
    </View>
  );
}

// MARK: - النصائح

function TipsCard({ tips }: { tips: CareTip[] }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="نصائح اليوم لمقدم الرعاية" icon="heart" tint={colors.success} />
      <View style={{ gap: 10 }}>
        {tips.map((tip) => (
          <View key={tip.id} style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.field }}>
            <View style={{ width: 40, height: 40, borderRadius: 12, backgroundColor: colors.success + '1F', alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name={tip.icon} size={18} color={colors.success} />
            </View>
            <View style={{ flex: 1, gap: 4 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
                <T weight="semibold" size={15}>
                  {tip.title}
                </T>
                <View style={{ paddingHorizontal: 6, paddingVertical: 2, borderRadius: 8, backgroundColor: colors.success + '1F' }}>
                  <T weight="bold" size={10} color={colors.success}>
                    {tip.category}
                  </T>
                </View>
              </View>
              <T size={13} color={colors.textSecondary}>
                {tip.text}
              </T>
            </View>
          </View>
        ))}
      </View>
      <T size={12} color={colors.textSecondary} style={{ marginTop: 10 }}>
        تتبدل النصائح يومياً، وتُختار أولاً ما يناسب الأنماط المكتشفة.
      </T>
    </Card>
  );
}
