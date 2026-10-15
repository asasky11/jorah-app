import AsyncStorage from '@react-native-async-storage/async-storage';
import { useCallback, useEffect, useMemo, useState } from 'react';

import { newID, type MedicalProfile } from './model';
import { useStore } from './store';

/**
 * مطابق لـ Models/HealthAssessment.swift: بنية الاختبارات المعرفية (أسئلة بنقاط ونطاقات نتيجة)،
 * وكتالوج الاختبارات، ومخزن النتائج المحفوظ محلياً لكل مالك.
 */

// MARK: - بنية الاختبار

/** خيار إجابة بنقاطه كما في اختبارات وزارة الصحة («ذكر (1 نقطة)»). */
export interface AssessmentOption {
  title: string;
  points: number;
}

/** فئة مؤشر كتلة الجسم ونقاطها، للأسئلة المحسوبة من الطول والوزن. */
export interface BodyMassBand {
  /** أقل مؤشر كتلة يدخل في هذه الفئة. */
  minimumBMI: number;
  title: string;
  points: number;
}

export type AssessmentQuestionKind =
  /** اختيار واحد من خيارات محددة. */
  | { kind: 'singleChoice'; options: AssessmentOption[] }
  /** يُدخل المستخدم الطول والوزن فيُحسب مؤشر كتلة الجسم وتُمنح النقاط حسب فئته. */
  | { kind: 'bodyMass'; bands: BodyMassBand[] };

/** شرط ظهور سؤال تابع: يُعرض فقط إن اختير خيار معيّن في سؤال سابق. */
export interface AssessmentDependency {
  questionID: string;
  optionTitle: string;
}

export interface AssessmentQuestion {
  id: string;
  text: string;
  /** توضيح قصير تحت السؤال. */
  detail?: string;
  kind: AssessmentQuestionKind;
  dependsOn?: AssessmentDependency;
}

export type AssessmentLevel = 'low' | 'elevated' | 'high';

/** نطاق نتيجة وتفسيره والنصائح المرافقة. */
export interface AssessmentBand {
  /** الحدان مشمولان (ClosedRange في Swift). */
  min: number;
  max: number;
  level: AssessmentLevel;
  title: string;
  message: string;
  advice: string[];
}

/** اختبار معرفي كامل: أسئلة بنقاط، ونطاقات نتيجة، ومصدر رسمي. */
export interface HealthAssessment {
  id: string;
  title: string;
  summary: string;
  purpose: string;
  /** اسم أيقونة Ionicons المقابل لرمز SF في iOS. */
  icon: 'water' | 'heart' | 'fitness' | 'pulse';
  sourceName: string;
  sourceURL?: string;
  questions: AssessmentQuestion[];
  bands: AssessmentBand[];
  disclaimer: string;
  /** مدة الإجابة التقريبية بالدقائق للعرض في القائمة. */
  estimatedMinutes: number;
}

// MARK: - الإجابات والنتائج

export type AssessmentAnswer =
  | { kind: 'choice'; optionTitle: string; points: number }
  | { kind: 'bodyMass'; heightCM: number; weightKG: number; bmi: number; bandTitle: string; points: number }
  | { kind: 'notApplicable' };

export type AnswerMap = Record<string, AssessmentAnswer | undefined>;

export function answerPoints(answer: AssessmentAnswer): number {
  return answer.kind === 'notApplicable' ? 0 : answer.points;
}

export function answerDisplayText(answer: AssessmentAnswer): string {
  switch (answer.kind) {
    case 'choice':
      return answer.optionTitle;
    case 'bodyMass':
      return `${answer.bandTitle} (مؤشر الكتلة ${answer.bmi.toFixed(1)})`;
    case 'notApplicable':
      return 'لا ينطبق';
  }
}

export interface AssessmentResultRow {
  questionID: string;
  question: string;
  answer: string;
  points: number;
  maxPoints: number;
}

/** نتيجة محفوظة لاختبار واحد مع تفصيل نقاط كل سؤال. */
export interface AssessmentResult {
  id: string;
  assessmentID: string;
  /** تاريخ ISO 8601. */
  date: string;
  score: number;
  maxScore: number;
  level: AssessmentLevel;
  bandTitle: string;
  rows: AssessmentResultRow[];
}

// MARK: - منطق الاختبار (دوال مقابلة لخصائص HealthAssessment في Swift)

export function questionMaxPoints(question: AssessmentQuestion): number {
  const values = question.kind.kind === 'singleChoice' ? question.kind.options.map((o) => o.points) : question.kind.bands.map((b) => b.points);
  return values.length ? Math.max(...values) : 0;
}

/** هل يُعرض هذا السؤال بالنظر إلى الإجابات الحالية؟ */
export function questionApplies(question: AssessmentQuestion, answers: AnswerMap): boolean {
  if (!question.dependsOn) return true;
  const answer = answers[question.dependsOn.questionID];
  return answer?.kind === 'choice' && answer.optionTitle === question.dependsOn.optionTitle;
}

export function assessmentMaxScore(assessment: HealthAssessment): number {
  return assessment.questions.reduce((sum, q) => sum + questionMaxPoints(q), 0);
}

export function bandForScore(assessment: HealthAssessment, score: number): AssessmentBand | undefined {
  return assessment.bands.find((b) => score >= b.min && score <= b.max) ?? assessment.bands[assessment.bands.length - 1];
}

/** الأسئلة المعروضة فعلاً وفق الإجابات الحالية (الأسئلة التابعة تُخفى عند عدم انطباقها). */
export function visibleQuestions(assessment: HealthAssessment, answers: AnswerMap): AssessmentQuestion[] {
  return assessment.questions.filter((q) => questionApplies(q, answers));
}

/** يبني النتيجة النهائية من الإجابات، مع تفصيل نقاط كل سؤال. */
export function buildResult(assessment: HealthAssessment, answers: AnswerMap, date = new Date()): AssessmentResult {
  const rows: AssessmentResultRow[] = [];
  for (const question of assessment.questions) {
    if (!questionApplies(question, answers)) continue;
    const answer = answers[question.id] ?? { kind: 'notApplicable' };
    rows.push({
      questionID: question.id,
      question: question.text,
      answer: answerDisplayText(answer),
      points: answerPoints(answer),
      maxPoints: questionMaxPoints(question),
    });
  }
  const score = rows.reduce((sum, r) => sum + r.points, 0);
  const band = bandForScore(assessment, score);
  return {
    id: newID(),
    assessmentID: assessment.id,
    date: date.toISOString(),
    score,
    maxScore: rows.reduce((sum, r) => sum + r.maxPoints, 0),
    level: band?.level ?? 'low',
    bandTitle: band?.title ?? '',
    rows,
  };
}

/** إجابات مبدئية مستنتجة من الملف الطبي (الفئة العمرية)، يمكن للمستخدم تغييرها. */
export function prefilledAnswers(assessment: HealthAssessment, profile: MedicalProfile | null | undefined): AnswerMap {
  if (!profile || assessment.id !== prediabetesRisk.id) return {};
  const age = assessment.questions.find((q) => q.id === 'age');
  if (!age || age.kind.kind !== 'singleChoice') return {};
  const options = age.kind.options;
  let preset: string | undefined;
  switch (profile.ageGroup) {
    case 'under18':
    case 'from18To39':
      preset = options[0]?.title;
      break;
    case 'over60':
      preset = options[options.length - 1]?.title;
      break;
    case 'from40To59':
      preset = undefined;
  }
  const option = options.find((o) => o.title === preset);
  if (!option) return {};
  return { age: { kind: 'choice', optionTitle: option.title, points: option.points } };
}

/** صياغة النقاط كما في أداة وزارة الصحة. */
export function pointsText(points: number): string {
  if (points === 0) return '0';
  if (points === 1) return 'نقطة';
  if (points === 2) return 'نقطتان';
  return `${points} نقاط`;
}

// MARK: - مؤشر كتلة الجسم

export const BodyMassIndex = {
  /** مؤشر كتلة الجسم من الطول بالسنتيمتر والوزن بالكيلوغرام. */
  value(heightCM: number, weightKG: number): number | null {
    if (!(heightCM > 50 && heightCM < 260 && weightKG > 15 && weightKG < 400)) return null;
    const meters = heightCM / 100;
    return weightKG / (meters * meters);
  },
  /** الفئة المطابقة لمؤشر الكتلة من بين فئات السؤال (الأعلى عتبةً أولاً). */
  band(bmi: number, bands: BodyMassBand[]): BodyMassBand | undefined {
    return [...bands].sort((a, b) => b.minimumBMI - a.minimumBMI).find((b) => bmi >= b.minimumBMI);
  },
  /** يحوّل نصاً قد يحوي أرقاماً عربية أو فاصلة عشرية عربية إلى رقم. */
  parse(text: string): number | null {
    let normalized = '';
    for (const ch of text) {
      const code = ch.codePointAt(0) ?? 0;
      if (code >= 0x30 && code <= 0x39) normalized += ch;
      else if (code >= 0x0660 && code <= 0x0669) normalized += String(code - 0x0660); // أرقام عربية
      else if (code >= 0x06f0 && code <= 0x06f9) normalized += String(code - 0x06f0); // أرقام فارسية
      else if (ch === '.' || ch === '٫' || ch === ',') normalized += '.';
    }
    if (!normalized || normalized === '.') return null;
    const value = Number(normalized);
    return Number.isFinite(value) ? value : null;
  },
};

// MARK: - كتالوج الاختبارات

/**
 * اختبار خطر الإصابة بمرحلة ما قبل السكري كما تنشره وزارة الصحة السعودية
 * (أسئلة ونقاط مطابقة لصفحة أدوات الصحة، والسؤال السابع يُحسب من مؤشر كتلة الجسم).
 */
export const prediabetesRisk: HealthAssessment = {
  id: 'prediabetes-risk',
  title: 'اختبار خطر الإصابة بمرحلة ما قبل السكري',
  summary: '٧ أسئلة قصيرة تقدّر احتمال إصابتك بمرحلة ما قبل السكري.',
  purpose:
    'هو اختبار يساعدك في معرفة ما إذا كنت مُصابًا أو مُعرَّضًا لخطر الإصابة بمرحلة ما قبل السكري، للتمكن من الوقاية المبكرة، والقدرة على التحكم، وتجنب المضاعفات.',
  icon: 'water',
  sourceName: 'وزارة الصحة السعودية – أدوات الصحة',
  sourceURL: 'https://www.moh.gov.sa/healthawareness/medicaltools/pages/prediabetes-risk-test.aspx',
  questions: [
    {
      id: 'age',
      text: 'كم عمرك؟',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'أصغر من ٤٠ سنة', points: 0 },
          { title: '٤٠ – ٤٩ سنة', points: 1 },
          { title: '٥٠ – ٥٩ سنة', points: 2 },
          { title: '٦٠ سنة أو أكثر', points: 3 },
        ],
      },
    },
    {
      id: 'sex',
      text: 'هل أنت ذكر أم أنثى؟',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'ذكر', points: 1 },
          { title: 'أنثى', points: 0 },
        ],
      },
    },
    {
      id: 'gestational',
      text: 'هل تم تشخيصك بسكري الحمل من قبل؟',
      detail: 'يُسأل للإناث فقط.',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'نعم', points: 1 },
          { title: 'لا', points: 0 },
        ],
      },
      dependsOn: { questionID: 'sex', optionTitle: 'أنثى' },
    },
    {
      id: 'family',
      text: 'هل لديك أب أو أم أو أخ أو أخت مصاب بالسكري؟',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'نعم', points: 1 },
          { title: 'لا', points: 0 },
        ],
      },
    },
    {
      id: 'highSugar',
      text: 'هل تم تشخيصك بارتفاع مستوى السكر في الدم من قبل؟',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'نعم', points: 1 },
          { title: 'لا', points: 0 },
        ],
      },
    },
    {
      id: 'exercise',
      text: 'هل تمارس الرياضة؟',
      kind: {
        kind: 'singleChoice',
        options: [
          { title: 'نعم', points: 0 },
          { title: 'لا', points: 1 },
        ],
      },
    },
    {
      id: 'bodyMass',
      text: 'ما هو تصنيف وزن جسمك؟',
      detail: 'أدخل طولك ووزنك ليُحسب تصنيف الوزن تلقائياً وفق مؤشر كتلة الجسم.',
      kind: {
        kind: 'bodyMass',
        bands: [
          { minimumBMI: 0, title: 'وزن طبيعي أو أقل', points: 0 },
          { minimumBMI: 25, title: 'زيادة في الوزن', points: 1 },
          { minimumBMI: 30, title: 'سمنة', points: 2 },
          { minimumBMI: 40, title: 'سمنة مفرطة', points: 3 },
        ],
      },
    },
  ],
  bands: [
    {
      min: 0,
      max: 4,
      level: 'low',
      title: 'خطر منخفض',
      message: 'نتيجتك تشير إلى عدم إصابتك بمرحلة ما قبل السكري. استمر بالالتزام بنظام حياة صحي والحفاظ على صحتك.',
      advice: ['حافظ على نشاط بدني ١٥٠ دقيقة أسبوعياً على الأقل.', 'قلّل السكريات والمشروبات المحلّاة.', 'أعد الاختبار سنوياً أو عند تغيّر وزنك.'],
    },
    {
      min: 5,
      max: 11,
      level: 'high',
      title: 'خطر مرتفع',
      message:
        'أنت أكثر عرضة للإصابة بمرحلة ما قبل السكري وبالتالي الإصابة بالسكري من النوع الثاني. تذكّر أن النتيجة غير دقيقة ولا بد من زيارة الطبيب لعمل الفحوصات التشخيصية اللازمة.',
      advice: [
        'احجز موعداً مع طبيب الأسرة لفحص السكر الصائم أو التراكمي (HbA1c).',
        'خسارة ٥ إلى ٧٪ من الوزن تقلل خطر السكري بوضوح.',
        'امشِ ٣٠ دقيقة يومياً ٥ أيام في الأسبوع.',
        'شارك النتيجة مع مقدم الرعاية ليتابع معك.',
      ],
    },
  ],
  disclaimer: 'هذا الاختبار للتوعية والتقدير المبدئي فقط ولا يغني عن التشخيص الطبي. الأسئلة والنقاط منقولة من أداة وزارة الصحة.',
  estimatedMinutes: 2,
};

/** الاختبارات المعرفية المتاحة في التطبيق. إضافة اختبار جديد تعني إضافة بياناته هنا فقط. */
export const AssessmentCatalog = {
  all: [prediabetesRisk] as HealthAssessment[],
  assessment(id: string): HealthAssessment | undefined {
    return AssessmentCatalog.all.find((a) => a.id === id);
  },
};

// MARK: - مخزن النتائج (AssessmentStore)

const MAX_RESULTS = 100;
const resultsKey = (owner: string) => `jorah.assessmentResults.${owner}`;

/** يحفظ نتائج الاختبارات محلياً (لكل مالك) ليتابع المستخدم تغيّرها مع الوقت. */
export function useAssessmentStore(ownerOverride?: string | null) {
  const store = useStore();
  const owner = ownerOverride === undefined ? store.owner : ownerOverride;
  // الحالة مرتبطة بالمالك: تبدّل المالك يُظهر سجلاً فارغاً فوراً حتى يُحمّل سجله دون setState متزامن داخل التأثير.
  const [loaded, setLoadedState] = useState<{ owner: string | null; results: AssessmentResult[] }>({ owner: null, results: [] });
  const isLoaded = loaded.owner === owner && owner !== null;
  const results = useMemo(() => (isLoaded ? loaded.results : []), [isLoaded, loaded.results]);
  const setResults = useCallback((next: AssessmentResult[]) => setLoadedState({ owner, results: next }), [owner]);

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    (async () => {
      let saved: AssessmentResult[] = [];
      try {
        const raw = await AsyncStorage.getItem(resultsKey(owner));
        if (raw) {
          const parsed: unknown = JSON.parse(raw);
          if (Array.isArray(parsed)) saved = parsed as AssessmentResult[];
        }
      } catch {
        // ملف تالف: نبدأ بسجل فارغ.
      }
      if (!cancelled) setLoadedState({ owner, results: saved });
    })();
    return () => {
      cancelled = true;
    };
  }, [owner]);

  const persist = useCallback(
    (next: AssessmentResult[]) => {
      setResults(next);
      if (owner) AsyncStorage.setItem(resultsKey(owner), JSON.stringify(next));
    },
    [owner, setResults]
  );

  const save = useCallback(
    (result: AssessmentResult) => {
      const next = [result, ...results];
      persist(next.length > MAX_RESULTS ? next.slice(0, MAX_RESULTS) : next);
    },
    [results, persist]
  );

  const remove = useCallback((result: AssessmentResult) => persist(results.filter((r) => r.id !== result.id)), [results, persist]);

  const latest = useCallback((assessmentID: string) => results.find((r) => r.assessmentID === assessmentID), [results]);
  const resultsFor = useCallback((assessmentID: string) => results.filter((r) => r.assessmentID === assessmentID), [results]);

  return useMemo(() => ({ results, isLoaded, save, remove, latest, resultsFor }), [results, isLoaded, save, remove, latest, resultsFor]);
}
