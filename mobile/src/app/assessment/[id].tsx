import { router, useLocalSearchParams } from 'expo-router';
import { useCallback, useMemo, useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { ScreenHeader } from '@/components/ScreenHeader';
import { BodyMassInput, OptionButton, ProgressBar } from '@/components/assessments/QuestionPieces';
import { AssessmentResultScreen } from '@/components/assessments/ResultScreen';
import { Card, EmptyState, Ionicons, PrimaryButton, T } from '@/components/ui';
import {
  AssessmentCatalog,
  BodyMassIndex,
  buildResult,
  prefilledAnswers,
  questionApplies,
  useAssessmentStore,
  visibleQuestions,
  type AnswerMap,
  type AssessmentOption,
  type AssessmentQuestion,
  type AssessmentResult,
  type BodyMassBand,
} from '@/lib/assessments';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * تشغيل اختبار معرفي: سؤال واحد في كل شاشة بخيارات كبيرة تُظهر نقاطها،
 * ثم شاشة نتيجة بالدرجة الكلية وتفسيرها ونقاط كل سؤال، وحفظها في السجل.
 */
export default function AssessmentRun() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const colors = useColors();
  const { snapshot } = useStore();
  const store = useAssessmentStore();
  const assessment = useMemo(() => (id ? AssessmentCatalog.assessment(id) : undefined), [id]);
  const profile = snapshot.profile;

  const [answers, setAnswers] = useState<AnswerMap>(() => (assessment ? prefilledAnswers(assessment, profile) : {}));
  const [index, setIndex] = useState(0);
  const [heightText, setHeightText] = useState('');
  const [weightText, setWeightText] = useState('');
  const [result, setResult] = useState<AssessmentResult | null>(null);

  /** الأسئلة المعروضة وفق الإجابات الحالية (سؤال سكري الحمل يظهر للإناث فقط). */
  const questions = useMemo(() => (assessment ? visibleQuestions(assessment, answers) : []), [assessment, answers]);
  const current: AssessmentQuestion | undefined = questions[index];
  const isLast = index >= questions.length - 1;
  const canAdvance = current ? answers[current.id] !== undefined : false;

  const select = useCallback(
    (option: AssessmentOption, question: AssessmentQuestion) => {
      if (!assessment) return;
      setAnswers((previous) => {
        const next: AnswerMap = { ...previous, [question.id]: { kind: 'choice', optionTitle: option.title, points: option.points } };
        // تغيير إجابة يتحكم في ظهور سؤال تابع يُسقط إجابة ذلك السؤال.
        for (const dependent of assessment.questions) {
          if (dependent.dependsOn?.questionID === question.id && !questionApplies(dependent, next)) delete next[dependent.id];
        }
        return next;
      });
    },
    [assessment]
  );

  const updateBodyMass = useCallback((question: AssessmentQuestion, bands: BodyMassBand[], height: string, weight: string) => {
    const h = BodyMassIndex.parse(height);
    const w = BodyMassIndex.parse(weight);
    const bmi = h !== null && w !== null ? BodyMassIndex.value(h, w) : null;
    const band = bmi !== null ? BodyMassIndex.band(bmi, bands) : undefined;
    setAnswers((previous) => {
      const next = { ...previous };
      if (h === null || w === null || bmi === null || !band) delete next[question.id];
      else next[question.id] = { kind: 'bodyMass', heightCM: h, weightKG: w, bmi, bandTitle: band.title, points: band.points };
      return next;
    });
  }, []);

  const advance = () => {
    if (!assessment) return;
    if (isLast) {
      const computed = buildResult(assessment, answers);
      store.save(computed);
      setResult(computed);
    } else {
      setIndex((i) => i + 1);
    }
  };

  const restart = () => {
    setResult(null);
    setIndex(0);
    setHeightText('');
    setWeightText('');
    setAnswers(assessment ? prefilledAnswers(assessment, profile) : {});
  };

  if (!assessment) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.background }}>
        <ScreenHeader title="التقييمات الصحية" />
        <Card style={{ margin: metrics.screenMargin }}>
          <EmptyState icon="help-circle-outline" title="الاختبار غير موجود" detail="عد إلى قائمة التقييمات واختر اختباراً متاحاً." />
        </Card>
      </View>
    );
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title={result ? 'النتيجة' : `السؤال ${index + 1} من ${questions.length}`} />
      {result ? (
        <AssessmentResultScreen assessment={assessment} result={result} onRetake={restart} onAddAppointment={() => router.push('/add-appointment')} />
      ) : current ? (
        <QuestionScreen
          question={current}
          progress={(index + 1) / Math.max(questions.length, 1)}
          disclaimer={assessment.disclaimer}
          answers={answers}
          heightText={heightText}
          weightText={weightText}
          onHeight={(text) => {
            setHeightText(text);
            if (current.kind.kind === 'bodyMass') updateBodyMass(current, current.kind.bands, text, weightText);
          }}
          onWeight={(text) => {
            setWeightText(text);
            if (current.kind.kind === 'bodyMass') updateBodyMass(current, current.kind.bands, heightText, text);
          }}
          onSelect={(option) => select(option, current)}
          canGoBack={index > 0}
          onBack={() => setIndex((i) => i - 1)}
          isLast={isLast}
          canAdvance={canAdvance}
          onAdvance={advance}
        />
      ) : null}
    </View>
  );
}

// MARK: - شاشة السؤال

function QuestionScreen({
  question,
  progress,
  disclaimer,
  answers,
  heightText,
  weightText,
  onHeight,
  onWeight,
  onSelect,
  canGoBack,
  onBack,
  isLast,
  canAdvance,
  onAdvance,
}: {
  question: AssessmentQuestion;
  progress: number;
  disclaimer: string;
  answers: AnswerMap;
  heightText: string;
  weightText: string;
  onHeight: (text: string) => void;
  onWeight: (text: string) => void;
  onSelect: (option: AssessmentOption) => void;
  canGoBack: boolean;
  onBack: () => void;
  isLast: boolean;
  canAdvance: boolean;
  onAdvance: () => void;
}) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const answer = answers[question.id];

  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView
        contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 16 }}
        showsVerticalScrollIndicator={false}
        keyboardDismissMode="interactive"
        keyboardShouldPersistTaps="handled"
      >
        <ProgressBar progress={progress} />

        <Card style={{ gap: 8 }}>
          <T weight="bold" size={20}>
            {question.text}
          </T>
          {question.detail && (
            <T size={13} color={colors.textSecondary}>
              {question.detail}
            </T>
          )}
        </Card>

        {question.kind.kind === 'singleChoice' ? (
          <View style={{ gap: 10 }}>
            {question.kind.options.map((option) => (
              <OptionButton key={option.title} option={option} isSelected={answer?.kind === 'choice' && answer.optionTitle === option.title} onPress={() => onSelect(option)} />
            ))}
          </View>
        ) : (
          <BodyMassInput heightText={heightText} weightText={weightText} onHeightChange={onHeight} onWeightChange={onWeight} bands={question.kind.bands} answer={answer} />
        )}

        <T size={11} color={colors.textSecondary} center style={{ paddingHorizontal: 8 }}>
          {disclaimer}
        </T>
      </ScrollView>

      <View
        style={{
          flexDirection: 'row',
          gap: 10,
          paddingHorizontal: metrics.screenMargin,
          paddingTop: 10,
          paddingBottom: Math.max(insets.bottom, 10),
          borderTopWidth: 1,
          borderTopColor: colors.separator,
          backgroundColor: colors.background,
        }}
      >
        {canGoBack && (
          <Pressable
            accessibilityRole="button"
            onPress={onBack}
            style={({ pressed }) => ({
              width: 110,
              height: 54,
              borderRadius: 16,
              backgroundColor: colors.field,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            <Ionicons name="chevron-forward" size={18} color={colors.textPrimary} />
            <T weight="bold" size={15}>
              السابق
            </T>
          </Pressable>
        )}
        <PrimaryButton
          title={isLast ? 'عرض النتيجة' : 'التالي'}
          icon={isLast ? 'checkmark-circle' : 'chevron-back'}
          tint={colors.appointment}
          height={54}
          disabled={!canAdvance}
          onPress={onAdvance}
          style={{ flex: 1, borderRadius: 16 }}
        />
      </View>
    </KeyboardAvoidingView>
  );
}
