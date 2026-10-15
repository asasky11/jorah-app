import {
  contextWarnings,
  interactions as catalogInteractions,
  maxSeverity,
  normalize,
  patientTip,
  severityRank,
  type DrugInteraction,
  type InteractionSeverity,
  type NormalizedDrug,
  type PreferredTiming,
} from './drugCatalog';
import { standardRoutine, type DailyRoutine, type IntakeInstruction, type MedicalProfile } from './model';

/**
 * محرك الجدولة الذكية (Models/ScheduleAdvisor.swift): تطبيع الاسم، سحب سياق المريض، التوقيت الحيوي
 * وربط الوجبات، ثم فحص التعارضات واتخاذ القرار (آمن، تعديل آلي، تجميد).
 */

/** وقت مقترح لجرعة مع سبب مفهوم لمقدم الرعاية. */
export interface SuggestedDoseTime {
  /** دقائق من منتصف الليل. */
  minutes: number;
  reason: string;
}

/** قرار الخوارزمية بعد فحص التعارضات والسلامة. */
export type ScheduleVerdict = 'safe' | 'adjusted' | 'frozen';

export interface ScheduleAnalysis {
  drug: NormalizedDrug;
  suggestedTimes: SuggestedDoseTime[];
  interactions: DrugInteraction[];
  contextWarnings: DrugInteraction[];
  verdict: ScheduleVerdict;
  patientTip: string;
}

export const analysisMaxSeverity = (analysis: ScheduleAnalysis): InteractionSeverity | null =>
  maxSeverity([...analysis.interactions, ...analysis.contextWarnings]);

export const criticalIssues = (analysis: ScheduleAnalysis): DrugInteraction[] =>
  [...analysis.interactions, ...analysis.contextWarnings].filter((i) => i.severity === 'critical');

export const isKnownDrug = (analysis: ScheduleAnalysis) => analysis.drug.entry !== null;

/** دواء حالي بأوقاته اليومية، لحساب الفواصل الزمنية. */
export interface ExistingMedication {
  name: string;
  dailyMinutes: number[];
}

/** الفاصل الزمني الافتراضي الذي يُضاف عند التعارض المتوسط إن لم تحدد القاعدة غيره. */
export const DEFAULT_GAP_HOURS = 2;

export const minutesOfDate = (date: Date) => date.getHours() * 60 + date.getMinutes();

/** وقت اليوم المقابل للدقائق، على تاريخ معيّن. */
export function timeOnDay(minutes: number, day = new Date()): Date {
  const clamped = Math.min(Math.max(minutes, 0), 23 * 60 + 59);
  const date = new Date(day);
  date.setHours(Math.floor(clamped / 60), clamped % 60, 0, 0);
  return date;
}

export function analyze(params: {
  name: string;
  instruction: IntakeInstruction;
  dosesPerDay: number;
  profile: MedicalProfile | null | undefined;
  existing: ExistingMedication[];
}): ScheduleAnalysis {
  const { name, instruction, dosesPerDay, profile, existing } = params;
  const drug = normalize(name);
  const routine = profile?.routine ?? standardRoutine;
  const effectiveInstruction: IntakeInstruction = instruction !== 'none' ? instruction : drug.entry?.defaultInstruction ?? 'none';
  const interactions = catalogInteractions(name, existing.map((m) => m.name));
  const warnings = contextWarnings(name, profile);

  let times = baseTimes(Math.max(1, dosesPerDay), drug.entry?.timing ?? 'anyTime', effectiveInstruction, routine);
  times = applyGaps(times, interactions, existing, routine);

  const severity = maxSeverity([...interactions, ...warnings]);
  const verdict: ScheduleVerdict = severity === 'critical' ? 'frozen' : severity ? 'adjusted' : 'safe';

  return {
    drug,
    suggestedTimes: times,
    interactions,
    contextWarnings: warnings,
    verdict,
    patientTip: patientTip(name, effectiveInstruction),
  };
}

// MARK: التوقيت الحيوي وربط الوجبات

interface Anchor {
  minutes: number;
  mealName: string;
  isBedtime: boolean;
}

function baseTimes(count: number, timing: PreferredTiming, instruction: IntakeInstruction, routine: DailyRoutine): SuggestedDoseTime[] {
  const breakfast: Anchor = { minutes: routine.breakfastMinutes, mealName: 'الإفطار', isBedtime: false };
  const lunch: Anchor = { minutes: routine.lunchMinutes, mealName: 'الغداء', isBedtime: false };
  const dinner: Anchor = { minutes: routine.dinnerMinutes, mealName: 'العشاء', isBedtime: false };
  const bedtime: Anchor = { minutes: routine.bedtimeMinutes, mealName: 'النوم', isBedtime: true };

  let anchors: Anchor[];
  switch (count) {
    case 1:
      if (instruction === 'beforeSleep' || timing === 'bedtime') anchors = [bedtime];
      else if (timing === 'evening') anchors = [dinner];
      else anchors = [breakfast];
      break;
    case 2:
      anchors = instruction === 'beforeSleep' ? [breakfast, bedtime] : [breakfast, dinner];
      break;
    case 3:
      anchors = [breakfast, lunch, dinner];
      break;
    default:
      anchors = [breakfast, lunch, dinner, bedtime];
  }

  return anchors.map((anchor, index) => {
    const isLast = index === anchors.length - 1;
    if (anchor.isBedtime) return { minutes: anchor.minutes - 30, reason: 'قبل النوم بنصف ساعة' };
    switch (instruction) {
      case 'withFood':
        return { minutes: anchor.minutes, reason: `مع ${anchor.mealName} لأن الدواء يُؤخذ مع الأكل` };
      case 'beforeFood':
        return { minutes: anchor.minutes - 30, reason: `قبل ${anchor.mealName} بنصف ساعة لأن الدواء يُؤخذ قبل الأكل` };
      case 'emptyStomach':
        return index === 0
          ? { minutes: Math.max(routine.wakeMinutes, anchor.minutes - 60), reason: 'على الريق عند الاستيقاظ، قبل الإفطار بساعة' }
          : { minutes: anchor.minutes - 60, reason: `قبل ${anchor.mealName} بساعة على معدة فارغة` };
      case 'beforeSleep':
        if (isLast) return { minutes: routine.bedtimeMinutes - 30, reason: 'قبل النوم بنصف ساعة' };
        break;
      default:
        break;
    }
    if (timing === 'morning' && index === 0) return { minutes: anchor.minutes, reason: 'صباحاً مع الإفطار، وهو التوقيت الأنسب لهذا الدواء' };
    if (timing === 'evening' && isLast) return { minutes: anchor.minutes, reason: 'مساءً مع العشاء، وهو التوقيت الأنسب لهذا الدواء' };
    return { minutes: anchor.minutes, reason: `مع ${anchor.mealName} ليسهل تذكّرها` };
  });
}

// MARK: الفواصل الزمنية

function applyGaps(times: SuggestedDoseTime[], interactions: DrugInteraction[], existing: ExistingMedication[], routine: DailyRoutine): SuggestedDoseTime[] {
  const gapped = interactions.filter((i) => severityRank[i.severity] < severityRank.critical && i.gapHours != null);
  if (!gapped.length) return times;

  const adjusted = [...times];
  for (const interaction of gapped) {
    const other = existing.find((m) => m.name === interaction.otherName);
    if (!other) continue;
    const gap = (interaction.gapHours ?? DEFAULT_GAP_HOURS) * 60;
    for (let index = 0; index < adjusted.length; index++) {
      const clash = other.dailyMinutes.find((m) => Math.abs(m - adjusted[index].minutes) < gap);
      if (clash === undefined) continue;
      let shifted = clash + gap;
      if (shifted > routine.bedtimeMinutes) shifted = Math.max(routine.wakeMinutes, clash - gap);
      const hours = gap / 60;
      const gapText = hours === 1 ? 'ساعة' : hours === 2 ? 'ساعتين' : `${hours} ساعات`;
      adjusted[index] = { minutes: shifted, reason: `أُزيحت لترك فاصل ${gapText} عن ${other.name}` };
    }
  }
  return adjusted.sort((a, b) => a.minutes - b.minutes);
}
