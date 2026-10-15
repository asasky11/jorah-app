import { router } from 'expo-router';
import { Pressable, ScrollView, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { ScoreBadge } from '@/components/assessments/ScoreBadge';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { AssessmentCatalog, assessmentMaxScore, useAssessmentStore, type AssessmentResult, type HealthAssessment } from '@/lib/assessments';
import { metrics, useColors } from '@/theme';

/** مركز «التقييمات الصحية»: الاختبارات المعرفية المتاحة مع آخر نتيجة لكل منها، وسجل النتائج السابقة. */
export default function AssessmentsHub() {
  const colors = useColors();
  const store = useAssessmentStore();

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="التقييمات الصحية" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false}>
        <IntroCard />
        {AssessmentCatalog.all.map((assessment) => (
          <AssessmentCard key={assessment.id} assessment={assessment} latest={store.latest(assessment.id)} onStart={() => router.push(`/assessment/${assessment.id}`)} />
        ))}
        {store.results.length > 0 && <HistoryCard results={store.results} onDelete={store.remove} />}
      </ScrollView>
    </View>
  );
}

// MARK: - البطاقات

function IntroCard() {
  const colors = useColors();
  return (
    <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
      <View style={{ width: 52, height: 52, borderRadius: 14, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name="checkbox-outline" size={26} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 4 }}>
        <T weight="bold" size={16}>
          أجب عن أسئلة قصيرة واحصل على درجة
        </T>
        <T size={13} color={colors.textSecondary}>
          لكل إجابة نقاط، ومجموعها يحدد مستوى الخطر مع نصائح عملية. الاختبارات منقولة من أدوات وزارة الصحة.
        </T>
      </View>
    </Card>
  );
}

const assessmentIcons: Record<HealthAssessment['icon'], IconName> = {
  water: 'water',
  heart: 'heart',
  fitness: 'fitness',
  pulse: 'pulse',
};

function AssessmentCard({ assessment, latest, onStart }: { assessment: HealthAssessment; latest?: AssessmentResult; onStart: () => void }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title={assessment.title} icon={assessmentIcons[assessment.icon]} tint={colors.appointment} />
      <T size={14} color={colors.textSecondary}>
        {assessment.summary}
      </T>
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12, marginTop: 8 }}>
        <Meta icon="list-outline" text={`${assessment.questions.length} أسئلة`} />
        <Meta icon="time-outline" text={`نحو ${assessment.estimatedMinutes} دقيقة`} />
        <Meta icon="calculator-outline" text={`من ${assessmentMaxScore(assessment)} نقطة`} />
      </View>

      {latest && (
        <>
          <Divider />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
            <ScoreBadge score={latest.score} maxScore={latest.maxScore} level={latest.level} size={44} />
            <View style={{ flex: 1, gap: 2 }}>
              <T weight="semibold" size={14}>
                آخر نتيجة: {latest.bandTitle}
              </T>
              <T size={12} color={colors.textSecondary}>
                {new Date(latest.date).toLocaleDateString('ar', { weekday: 'short', day: 'numeric', month: 'long', year: 'numeric' })}
              </T>
            </View>
          </View>
        </>
      )}

      <PrimaryButton title={latest ? 'إعادة الاختبار' : 'ابدأ الاختبار'} icon="play" tint={colors.appointment} height={48} onPress={onStart} style={{ marginTop: 10 }} />
    </Card>
  );
}

function Meta({ icon, text }: { icon: IconName; text: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
      <Ionicons name={icon} size={13} color={colors.textSecondary} />
      <T size={12} color={colors.textSecondary}>
        {text}
      </T>
    </View>
  );
}

function HistoryCard({ results, onDelete }: { results: AssessmentResult[]; onDelete: (result: AssessmentResult) => void }) {
  const colors = useColors();
  const recent = results.slice(0, 12);
  return (
    <Card>
      <CardHeader title="سجل النتائج" icon="time-outline" tint={colors.warning} />
      {recent.map((result, index) => (
        <View key={result.id}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
            <ScoreBadge score={result.score} maxScore={result.maxScore} level={result.level} size={40} />
            <View style={{ flex: 1, gap: 2 }}>
              <T weight="semibold" size={14} numberOfLines={1}>
                {AssessmentCatalog.assessment(result.assessmentID)?.title ?? result.assessmentID}
              </T>
              <T size={12} color={colors.textSecondary}>
                {result.bandTitle} • {new Date(result.date).toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })}
              </T>
            </View>
            <Pressable
              accessibilityRole="button"
              accessibilityLabel="حذف النتيجة"
              onPress={() => onDelete(result)}
              style={{ width: metrics.minTouch, height: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}
            >
              <Ionicons name="trash-outline" size={20} color={colors.alert} />
            </Pressable>
          </View>
          {index < recent.length - 1 && <Divider />}
        </View>
      ))}
    </Card>
  );
}
