import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useSyncExternalStore } from 'react';

import { brandName, entryFor } from './drugCatalog';
import type { CheckInFeeling } from './doseCheckIn';

/**
 * ملف الأعراض الجانبية لكل مادة فعالة من نشرة الدواء الرسمية لإدارة الغذاء والدواء الأمريكية (openFDA / DailyMed)،
 * منقول عن DrugSideEffectService.swift في iOS. لا تأليف: كل عرض مذكور وُجد نصه فعلاً في النشرة، ويُحفظ رابط النشرة.
 */

export interface SideEffect {
  key: string;
  titleAr: string;
  /** الشعور الذي يفسّره هذا العرض في أزرار المتابعة؛ null لأعراض لا زر لها (صداع، سعال…). */
  feeling: CheckInFeeling | null;
  keywords: string[];
}

export interface SideEffectWarning {
  key: string;
  titleAr: string;
  keywords: string[];
}

export interface DrugSideEffectProfile {
  ingredient: string;
  /** هل وُجدت نشرة رسمية لهذه المادة؟ (يُحفظ الغياب أيضاً حتى لا يُعاد الطلب كل مرة). */
  found: boolean;
  /** الأعراض الشائعة بمفاتيح المعجم، الأسبق ذكراً في النشرة أولاً. */
  common: string[];
  /** علامات تستدعي مراجعة الطبيب أو الطوارئ فوراً. */
  serious: string[];
  sourceURL?: string;
  labelDate?: string;
  fetchedAt: number;
}

export const sideEffects: SideEffect[] = [
  { key: 'dizziness', titleAr: 'دوخة', feeling: 'dizzy', keywords: ['dizz', 'vertigo', 'lightheaded'] },
  { key: 'hypotension', titleAr: 'هبوط الضغط', feeling: 'dizzy', keywords: ['hypotension', 'low blood pressure'] },
  { key: 'hypoglycemia', titleAr: 'هبوط السكر', feeling: 'dizzy', keywords: ['hypoglyc'] },
  { key: 'drowsiness', titleAr: 'نعاس', feeling: 'tired', keywords: ['somnolence', 'drowsi', 'sedation'] },
  { key: 'fatigue', titleAr: 'إرهاق وتعب', feeling: 'tired', keywords: ['fatigue', 'asthenia', 'lethargy', 'tiredness'] },
  { key: 'nausea', titleAr: 'غثيان أو قيء', feeling: 'stomach', keywords: ['nausea', 'vomit'] },
  { key: 'abdominalPain', titleAr: 'ألم أو انزعاج في البطن', feeling: 'stomach', keywords: ['abdominal pain', 'dyspepsia', 'stomach', 'indigestion', 'heartburn', 'epigastric'] },
  { key: 'diarrhea', titleAr: 'إسهال', feeling: 'stomach', keywords: ['diarrhea', 'diarrhoea'] },
  { key: 'constipation', titleAr: 'إمساك', feeling: 'stomach', keywords: ['constipation'] },
  { key: 'headache', titleAr: 'صداع', feeling: null, keywords: ['headache'] },
  { key: 'edema', titleAr: 'تورّم في القدمين', feeling: null, keywords: ['edema', 'oedema'] },
  { key: 'cough', titleAr: 'سعال جاف', feeling: null, keywords: ['cough'] },
  { key: 'rash', titleAr: 'طفح أو حكة جلدية', feeling: null, keywords: ['rash', 'pruritus', 'itching', 'urticaria'] },
  { key: 'dryMouth', titleAr: 'جفاف الفم', feeling: null, keywords: ['dry mouth', 'xerostomia'] },
  { key: 'palpitations', titleAr: 'خفقان', feeling: null, keywords: ['palpitation', 'tachycardia'] },
  { key: 'insomnia', titleAr: 'أرق', feeling: null, keywords: ['insomnia'] },
  { key: 'musclePain', titleAr: 'ألم أو تشنج عضلي', feeling: null, keywords: ['myalgia', 'muscle pain', 'muscle cramp'] },
  { key: 'flushing', titleAr: 'احمرار الوجه', feeling: null, keywords: ['flushing'] },
  { key: 'blurredVision', titleAr: 'تشوش الرؤية', feeling: null, keywords: ['blurred vision', 'blurring of vision'] },
  { key: 'weightGain', titleAr: 'زيادة الوزن', feeling: null, keywords: ['weight gain'] },
];

/** بالترتيب من الأخطر؛ يُعرض أول أربعة منها وُجدت في النشرة. */
export const sideEffectWarnings: SideEffectWarning[] = [
  { key: 'angioedema', titleAr: 'تورّم الوجه أو اللسان أو الحلق، أو صعوبة التنفس', keywords: ['angioedema', 'anaphyla'] },
  { key: 'chestPain', titleAr: 'ألم في الصدر', keywords: ['chest pain', 'myocardial infarction'] },
  { key: 'syncope', titleAr: 'إغماء', keywords: ['syncope'] },
  { key: 'bleeding', titleAr: 'نزيف غير معتاد أو براز أسود', keywords: ['serious bleeding', 'hemorrhage', 'gastrointestinal bleeding'] },
  { key: 'liver', titleAr: 'اصفرار الجلد أو العينين', keywords: ['jaundice', 'hepatotoxicity', 'liver injury', 'liver damage', 'hepatic failure'] },
  { key: 'severeSkin', titleAr: 'طفح جلدي شديد مع تقشّر أو تقرّحات', keywords: ['stevens-johnson', 'toxic epidermal'] },
  { key: 'seizure', titleAr: 'تشنجات', keywords: ['seizure'] },
  { key: 'suicidal', titleAr: 'أفكار بإيذاء النفس', keywords: ['suicid'] },
  { key: 'rhabdo', titleAr: 'ألم عضلي شديد مع بول داكن', keywords: ['rhabdomyolysis'] },
];

const effectOf = (key: string) => sideEffects.find((effect) => effect.key === key);
const warningOf = (key: string) => sideEffectWarnings.find((warning) => warning.key === key);

export const commonEffectsOf = (profile: DrugSideEffectProfile): SideEffect[] =>
  profile.common.map(effectOf).filter((effect): effect is SideEffect => Boolean(effect));
export const seriousEffectsOf = (profile: DrugSideEffectProfile): SideEffectWarning[] =>
  profile.serious.map(warningOf).filter((warning): warning is SideEffectWarning => Boolean(warning));

/** هل تذكر النشرة عرضاً يفسّر هذا الشعور؟ */
export const profileLists = (profile: DrugSideEffectProfile, feeling: CheckInFeeling): boolean =>
  commonEffectsOf(profile).some((effect) => effect.feeling === feeling);

/** يستخرج الأعراض الشائعة (الأسبق ذكراً في مقطع الأعراض) والتحذيرات الشديدة من نص النشرة. */
export function extractSideEffects(adverse: string, warningsText: string): { common: string[]; serious: string[] } {
  const head = adverse.toLowerCase().slice(0, 2500);
  const positions: { key: string; offset: number }[] = [];
  for (const effect of sideEffects) {
    const offsets = effect.keywords.map((keyword) => head.indexOf(keyword)).filter((offset) => offset >= 0);
    if (offsets.length) positions.push({ key: effect.key, offset: Math.min(...offsets) });
  }
  let common = positions.sort((a, b) => a.offset - b.offset).slice(0, 6).map((p) => p.key);
  if (common.length < 2) {
    // نشرات تسبقها مقدمات: نوسّع البحث ونرتّب بعدد التكرار.
    const body = adverse.toLowerCase().slice(0, 12_000);
    common = sideEffects
      .map((effect) => ({ key: effect.key, count: effect.keywords.reduce((sum, keyword) => sum + body.split(keyword).length - 1, 0) }))
      .filter((entry) => entry.count > 0)
      .sort((a, b) => b.count - a.count)
      .slice(0, 6)
      .map((entry) => entry.key);
  }
  const corpus = `${warningsText} ${adverse}`.toLowerCase();
  const serious = sideEffectWarnings.filter((warning) => warning.keywords.some((keyword) => corpus.includes(keyword))).slice(0, 4).map((w) => w.key);
  return { common, serious };
}

// MARK: - المخزن

const CACHE_KEY = 'jorah.sideEffects.cache.v1';
const FRESH_MS = 30 * 86_400_000;
const MISSING_RETRY_MS = 7 * 86_400_000;

let profiles: Record<string, DrugSideEffectProfile> = {};
let loaded: Promise<void> | null = null;
const inFlight = new Set<string>();
const listeners = new Set<() => void>();
let version = 0;

const emit = () => {
  version += 1;
  listeners.forEach((listener) => listener());
};

function load(): Promise<void> {
  loaded ??= AsyncStorage.getItem(CACHE_KEY)
    .then((raw) => {
      if (!raw) return;
      const parsed = JSON.parse(raw) as unknown;
      if (parsed && typeof parsed === 'object') profiles = parsed as Record<string, DrugSideEffectProfile>;
      emit();
    })
    .catch(() => undefined);
  return loaded;
}

/** المادة اللاتينية التي يُبحث بها في النشرة: من الكتالوج، وإلا الاسم نفسه إن كان لاتينياً. */
export function queryIngredient(medicationName: string): string | null {
  const latin = entryFor(medicationName)?.latinIngredient;
  if (latin) {
    const first = latin.split(/[/+،,]/)[0].trim();
    return first ? usName(first) : null;
  }
  const brand = brandName(medicationName);
  return /[A-Za-z]/.test(brand) ? usName(brand) : null;
}

/** قاعدة FDA تفهرس بالاسم العام الأمريكي؛ نحوّل الأسماء البريطانية/الدولية الشائعة إليه. */
const usNames: Record<string, string> = {
  paracetamol: 'acetaminophen', salbutamol: 'albuterol', adrenaline: 'epinephrine', noradrenaline: 'norepinephrine',
  glibenclamide: 'glyburide', amoxycillin: 'amoxicillin', lignocaine: 'lidocaine', pethidine: 'meperidine',
  rifampicin: 'rifampin', 'glyceryl trinitrate': 'nitroglycerin', frusemide: 'furosemide', benzhexol: 'trihexyphenidyl',
};
const usName = (name: string) => usNames[name.toLowerCase()] ?? name;

const keyOf = (ingredient: string) => ingredient.toLowerCase();

/** الملف المخزَّن لدواء مجدول، إن وُجدت له نشرة رسمية. */
export function sideEffectProfileFor(medicationName: string): DrugSideEffectProfile | null {
  const ingredient = queryIngredient(medicationName);
  const profile = ingredient ? profiles[keyOf(ingredient)] : undefined;
  return profile?.found ? profile : null;
}

/** جملة تشرح للمريض أن الشعور المسجَّل مذكور في النشرة الرسمية، أو null إن لم يُذكر. */
export function sideEffectExplanation(feeling: CheckInFeeling, medicationName: string): string | null {
  const profile = sideEffectProfileFor(medicationName);
  if (!profile) return null;
  const titles = commonEffectsOf(profile).filter((effect) => effect.feeling === feeling).map((effect) => effect.titleAr);
  return titles.length ? `نشرة ${profile.ingredient} الرسمية (FDA) تذكر من آثاره الشائعة: ${titles.join('، ')}.` : null;
}

// MARK: - openFDA

interface Label {
  adverse_reactions?: string[];
  warnings?: string[];
  warnings_and_cautions?: string[];
  stop_use?: string[];
  ask_doctor?: string[];
  when_using?: string[];
  set_id?: string;
  effective_time?: string;
}

const missing = (ingredient: string): DrugSideEffectProfile => ({ ingredient, found: false, common: [], serious: [], fetchedAt: Date.now() });

/** يبحث بالمادة الفعالة (الاسم العام) ويأخذ أول نشرة فيها مقطع أعراض (وصفة) أو تحذيرات استخدام (دواء بلا وصفة). */
async function fetchProfile(ingredient: string): Promise<DrugSideEffectProfile> {
  const url = `https://api.fda.gov/drug/label.json?search=${encodeURIComponent(`openfda.generic_name:"${ingredient}"`)}&limit=5`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 15_000);
  try {
    const response = await fetch(url, { signal: controller.signal });
    // 404 في openFDA تعني «لا نتائج»، وهي إجابة صحيحة لا خطأ شبكة.
    if (response.status === 404) return missing(ingredient);
    if (!response.ok) throw new Error(`openFDA ${response.status}`);
    const labels = ((await response.json()) as { results?: Label[] }).results ?? [];
    const label = labels.find((l) => (l.adverse_reactions ?? []).length > 0) ?? labels.find((l) => (l.warnings ?? []).length > 0);
    if (!label) return missing(ingredient);
    const adverse = (label.adverse_reactions ?? []).join(' ');
    // نشرات الأدوية بلا وصفة تضع الأعراض تحت «توقف عن الاستخدام» و«عند الاستخدام».
    const otc = [...(label.when_using ?? []), ...(label.stop_use ?? []), ...(label.ask_doctor ?? [])].join(' ');
    const warningsText = `${[...(label.warnings_and_cautions ?? []), ...(label.warnings ?? [])].join(' ')} ${otc}`;
    const { common, serious } = extractSideEffects(adverse || otc, warningsText);
    return {
      ingredient, found: true, common, serious,
      sourceURL: label.set_id ? `https://dailymed.nlm.nih.gov/dailymed/lookup.cfm?setid=${label.set_id}` : 'https://open.fda.gov/apis/drug/label/',
      labelDate: label.effective_time, fetchedAt: Date.now(),
    };
  } finally {
    clearTimeout(timer);
  }
}

const isStale = (profile?: DrugSideEffectProfile) => !profile || Date.now() - profile.fetchedAt > (profile.found ? FRESH_MS : MISSING_RETRY_MS);

/** يحدّث ملف مادة واحدة إن لم يكن لها ملف حديث؛ فشل الاتصال لا يخزّن غياباً مزيفاً. */
export async function refreshSideEffects(ingredient: string): Promise<void> {
  await load();
  const key = keyOf(ingredient);
  if (inFlight.has(key) || !isStale(profiles[key])) return;
  inFlight.add(key);
  try {
    profiles = { ...profiles, [key]: await fetchProfile(ingredient) };
    AsyncStorage.setItem(CACHE_KEY, JSON.stringify(profiles)).catch(() => undefined);
    emit();
  } catch {
    // لا اتصال: نُبقي ما لدينا ونعيد المحاولة في المرة القادمة.
  } finally {
    inFlight.delete(key);
  }
}

/** يحدّث ملفات أدوية المستخدم المجدولة؛ يُستدعى عند تغيّر قائمة الأدوية وعند فتح التفاصيل. */
export async function refreshSideEffectsFor(medicationNames: string[]): Promise<void> {
  const seen = new Set<string>();
  for (const name of medicationNames) {
    const ingredient = queryIngredient(name);
    if (!ingredient || !seen.add(keyOf(ingredient))) continue;
    await refreshSideEffects(ingredient);
  }
}

/** ملف الأعراض لدواء مع جلبه عند الحاجة؛ `loading` صحيح حتى تنتهي المحاولة الأولى. */
export function useSideEffectProfile(medicationName: string): { profile: DrugSideEffectProfile | null; canLookUp: boolean; settled: boolean } {
  useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      load();
      return () => {
        listeners.delete(listener);
      };
    },
    () => version,
    () => version
  );
  const canLookUp = queryIngredient(medicationName) !== null;
  useEffect(() => {
    if (canLookUp) refreshSideEffectsFor([medicationName]);
  }, [medicationName, canLookUp]);
  const ingredient = queryIngredient(medicationName);
  const stored = ingredient ? profiles[keyOf(ingredient)] : undefined;
  return { profile: sideEffectProfileFor(medicationName), canLookUp, settled: Boolean(stored) };
}
