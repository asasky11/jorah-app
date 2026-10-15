import * as Linking from 'expo-linking';
import { Pressable, ScrollView, Share, View } from 'react-native';

import { ScoreBadge, levelTint } from '@/components/assessments/ScoreBadge';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { bandForScore, type AssessmentResult, type HealthAssessment } from '@/lib/assessments';
import { metrics, useColors } from '@/theme';

/** نص مشاركة النتيجة (رسالة أو واتساب لشريك الرعاية). */
export function shareText(assessment: HealthAssessment, result: AssessmentResult): string {
  const band = bandForScore(assessment, result.score);
  const lines = [
    `نتيجتي في «${assessment.title}» من تطبيق جرعة:`,
    `الدرجة ${result.score} من ${result.maxScore} — ${result.bandTitle}`,
    band?.message ?? '',
    '',
    ...result.rows.map((row, index) => `${index + 1}. ${row.question} ${row.answer} (${row.points}/${row.maxPoints})`),
    '',
    `بتاريخ ${new Date(result.date).toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })}`,
    `المصدر: ${assessment.sourceName}`,
    assessment.disclaimer,
  ];
  return lines.join('\n');
}

/** شاشة النتيجة: الدرجة الكلية وتفسيرها والنصائح ونقاط كل سؤال. */
export function AssessmentResultScreen({
  assessment,
  result,
  onRetake,
  onAddAppointment,
}: {
  assessment: HealthAssessment;
  result: AssessmentResult;
  onRetake: () => void;
  onAddAppointment: () => void;
}) {
  const colors = useColors();
  const band = bandForScore(assessment, result.score);
  const tint = levelTint(result.level, colors);

  return (
    <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false}>
      <Card style={{ alignItems: 'center', gap: 14, borderColor: tint + '66', borderWidth: 1.5 }}>
        <ScoreBadge score={result.score} maxScore={result.maxScore} level={result.level} size={132} />
        <T weight="bold" size={22} color={tint} center>
          {result.bandTitle}
        </T>
        <T size={15} center>
          {band?.message ?? ''}
        </T>
      </Card>

      {result.level !== 'low' && <PrimaryButton title="إضافة موعد فحص مع الطبيب" icon="calendar-outline" tint={colors.alert} height={54} onPress={onAddAppointment} />}

      <SecondaryButton title="مشاركة النتيجة" icon="share-social-outline" onPress={() => Share.share({ message: shareText(assessment, result) })} />

      {band && band.advice.length > 0 && (
        <Card>
          <CardHeader title="ماذا تفعل الآن؟" icon="bulb" tint={colors.warning} />
          <View style={{ gap: 10, paddingVertical: 4 }}>
            {band.advice.map((tip) => (
              <View key={tip} style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10 }}>
                <Ionicons name="checkmark-circle" size={20} color={colors.warning} style={{ width: 24 }} />
                <T size={14} style={{ flex: 1 }}>
                  {tip}
                </T>
              </View>
            ))}
          </View>
        </Card>
      )}

      <Card>
        <CardHeader title="نقاط كل سؤال" icon="list-outline" tint={colors.appointment} />
        {result.rows.map((row, index) => (
          <View key={row.questionID}>
            <View accessible style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12, paddingVertical: 8 }}>
              <View style={{ width: 26, height: 26, borderRadius: 13, backgroundColor: colors.appointment + '1F', alignItems: 'center', justifyContent: 'center' }}>
                <T weight="bold" size={12} color={colors.appointment}>
                  {index + 1}
                </T>
              </View>
              <View style={{ flex: 1, gap: 3 }}>
                <T weight="semibold" size={14}>
                  {row.question}
                </T>
                <T size={12} color={colors.textSecondary}>
                  {row.answer}
                </T>
              </View>
              <T weight="bold" size={14} color={row.points === 0 ? colors.success : row.points === row.maxPoints ? colors.alert : colors.warning}>
                {row.points} / {row.maxPoints}
              </T>
            </View>
            {index < result.rows.length - 1 && <Divider />}
          </View>
        ))}
      </Card>

      <View style={{ gap: 8, paddingHorizontal: 8, alignItems: 'center' }}>
        <T size={11} color={colors.textSecondary} center>
          {assessment.disclaimer}
        </T>
        {assessment.sourceURL && (
          <Pressable
            accessibilityRole="link"
            onPress={() => Linking.openURL(assessment.sourceURL!)}
            style={{ minHeight: metrics.minTouch, flexDirection: 'row', alignItems: 'center', gap: 6 }}
          >
            <Ionicons name="link-outline" size={15} color={colors.tint} />
            <T weight="semibold" size={12} color={colors.tint}>
              المصدر: {assessment.sourceName}
            </T>
          </Pressable>
        )}
      </View>

      <SecondaryButton title="إعادة الاختبار" icon="refresh-outline" height={50} onPress={onRetake} />
    </ScrollView>
  );
}
