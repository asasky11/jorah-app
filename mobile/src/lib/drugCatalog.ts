import AsyncStorage from '@react-native-async-storage/async-storage';
import { Platform } from 'react-native';

import type { IntakeInstruction, MedicalProfile } from './model';
import { RONZAC_SOURCE_TITLE, RONZAC_SOURCE_URL, ronzacEntries, ronzacLookup } from './ronzacCatalog';

/**
 * كتالوج الأدوية المحلي (Models/DrugCatalog.swift) وخدمة التعرف الذكي (Services/DrugLookupService.swift):
 * تطبيع الأسماء التجارية إلى المادة الفعالة، التوقيت الحيوي، ومصفوفة تداخلات الأدوية الشائعة
 * لكبار السن ومرضى الزهايمر. يعمل دون اتصال؛ RxNorm اختياري للأسماء الإنجليزية غير المعروفة.
 */

// MARK: - التصنيفات

export type DrugClass =
  | 'betaBlocker' | 'nonDihydropyridineCCB' | 'dihydropyridineCCB' | 'aceInhibitor' | 'arb' | 'diuretic'
  | 'anticoagulant' | 'antiplatelet' | 'nsaid' | 'analgesic' | 'statin'
  | 'biguanide' | 'sulfonylurea' | 'insulin'
  | 'protonPumpInhibitor' | 'thyroid' | 'calcium' | 'iron' | 'vitaminD' | 'omega3'
  | 'cholinesteraseInhibitor' | 'nmdaAntagonist' | 'benzodiazepine' | 'firstGenAntihistamine' | 'anticholinergic' | 'ssri'
  | 'fluoroquinolone' | 'levodopa'
  | 'penicillin' | 'macrolide' | 'cephalosporin' | 'tetracycline' | 'otherAntibiotic' | 'antifungal' | 'antiviral'
  | 'dpp4Inhibitor' | 'sglt2Inhibitor' | 'glp1Agonist' | 'otherAntidiabetic'
  | 'potassiumSparingDiuretic' | 'otherAntihypertensive' | 'alphaBlocker' | 'fiveAlphaReductase'
  | 'cardiacGlycoside' | 'antiarrhythmic' | 'nitrate' | 'pde5Inhibitor' | 'otherCardiac' | 'fibrate' | 'otherLipid'
  | 'corticosteroid' | 'opioid' | 'tricyclic' | 'snri' | 'otherAntidepressant' | 'antipsychotic' | 'anticonvulsant' | 'gabapentinoid' | 'zDrug' | 'triptan'
  | 'antiemetic' | 'h2Blocker' | 'antacid' | 'laxative' | 'otherGastro'
  | 'bronchodilator' | 'inhaledCorticosteroid' | 'leukotriene' | 'secondGenAntihistamine' | 'decongestant'
  | 'antithyroid' | 'antigout' | 'bisphosphonate' | 'dopamineAgonist' | 'immunosuppressant'
  | 'supplement' | 'mineral' | 'potassium' | 'otherMedication';

export const drugClassTitles: Record<DrugClass, string> = {
  penicillin: 'مضادات حيوية (بنسلين)',
  macrolide: 'مضادات حيوية (ماكروليد)',
  cephalosporin: 'مضادات حيوية (سيفالوسبورين)',
  tetracycline: 'مضادات حيوية (تتراسيكلين)',
  otherAntibiotic: 'مضادات حيوية',
  antifungal: 'مضادات الفطريات',
  antiviral: 'مضادات الفيروسات',
  dpp4Inhibitor: 'خافضات السكر (DPP-4)',
  sglt2Inhibitor: 'خافضات السكر (SGLT2)',
  glp1Agonist: 'خافضات السكر (GLP-1)',
  otherAntidiabetic: 'خافضات السكر (أخرى)',
  potassiumSparingDiuretic: 'مدرّات موفّرة للبوتاسيوم',
  otherAntihypertensive: 'أدوية الضغط (أخرى)',
  alphaBlocker: 'حاصرات ألفا (البروستاتا والضغط)',
  fiveAlphaReductase: 'أدوية تضخم البروستاتا',
  cardiacGlycoside: 'ديجوكسين',
  antiarrhythmic: 'منظّمات ضربات القلب',
  nitrate: 'موسّعات الشرايين (نيترات)',
  pde5Inhibitor: 'أدوية الضعف الجنسي (PDE5)',
  otherCardiac: 'أدوية القلب (أخرى)',
  fibrate: 'خافضات الدهون الثلاثية (فايبرات)',
  otherLipid: 'خافضات الكوليسترول (أخرى)',
  corticosteroid: 'كورتيزون',
  opioid: 'مسكّنات أفيونية',
  tricyclic: 'مضادات الاكتئاب ثلاثية الحلقات',
  snri: 'مضادات الاكتئاب (SNRI)',
  otherAntidepressant: 'مضادات الاكتئاب (أخرى)',
  antipsychotic: 'مضادات الذهان',
  anticonvulsant: 'أدوية الصرع',
  gabapentinoid: 'أدوية آلام الأعصاب',
  zDrug: 'منوّمات',
  triptan: 'أدوية الشقيقة',
  antiemetic: 'مضادات الغثيان',
  h2Blocker: 'مضادات الحموضة (H2)',
  antacid: 'مضادات الحموضة',
  laxative: 'ملينات',
  otherGastro: 'أدوية الجهاز الهضمي',
  bronchodilator: 'موسّعات الشعب الهوائية',
  inhaledCorticosteroid: 'بخاخات الكورتيزون',
  leukotriene: 'أدوية الربو (مونتيلوكاست)',
  secondGenAntihistamine: 'مضادات الهيستامين الحديثة',
  decongestant: 'مزيلات الاحتقان',
  antithyroid: 'أدوية فرط الغدة الدرقية',
  antigout: 'أدوية النقرس',
  bisphosphonate: 'أدوية هشاشة العظام',
  dopamineAgonist: 'أدوية باركنسون',
  immunosuppressant: 'مثبطات المناعة',
  supplement: 'مكملات غذائية وفيتامينات',
  mineral: 'معادن ومتعدد الفيتامينات',
  potassium: 'بوتاسيوم',
  otherMedication: 'أدوية أخرى',
  betaBlocker: 'حاصرات بيتا',
  nonDihydropyridineCCB: 'حاصرات قنوات الكالسيوم (قلبية)',
  dihydropyridineCCB: 'حاصرات قنوات الكالسيوم',
  aceInhibitor: 'مثبطات الإنزيم المحوّل',
  arb: 'حاصرات مستقبلات الأنجيوتنسين',
  diuretic: 'مدرّات البول',
  anticoagulant: 'مضادات التخثر',
  antiplatelet: 'مضادات الصفائح',
  nsaid: 'مضادات الالتهاب غير الستيرويدية',
  analgesic: 'مسكّنات',
  statin: 'خافضات الكوليسترول (ستاتين)',
  biguanide: 'خافضات السكر (بيغوانيد)',
  sulfonylurea: 'خافضات السكر (سلفونيل يوريا)',
  insulin: 'أنسولين',
  protonPumpInhibitor: 'مثبطات مضخة البروتون',
  thyroid: 'هرمون الغدة الدرقية',
  calcium: 'كالسيوم',
  iron: 'حديد',
  vitaminD: 'فيتامين د',
  omega3: 'أوميغا ٣',
  cholinesteraseInhibitor: 'أدوية الزهايمر (مثبطات الكولينستريز)',
  nmdaAntagonist: 'أدوية الزهايمر (ميمانتين)',
  benzodiazepine: 'مهدئات (بنزوديازيبين)',
  firstGenAntihistamine: 'مضادات الهيستامين القديمة',
  anticholinergic: 'مضادات الكولين',
  ssri: 'مضادات الاكتئاب (SSRI)',
  fluoroquinolone: 'مضادات حيوية (فلوروكينولون)',
  levodopa: 'ليفودوبا',
};

export const allDrugClasses = Object.keys(drugClassTitles) as DrugClass[];

/** فترة اليوم المفضلة للدواء وفق التوقيت الحيوي. */
export type PreferredTiming = 'morning' | 'evening' | 'bedtime' | 'anyTime' | 'withMeals';

export const timingTitles: Record<PreferredTiming, string> = {
  morning: 'صباحاً',
  evening: 'مساءً',
  bedtime: 'قبل النوم',
  anyTime: 'أي وقت ثابت',
  withMeals: 'مع الوجبات',
};

/** شدة التعارض: حرج يجمّد الجدولة، متوسط يعدّل المواعيد آلياً، خفيف يُكتفى بفاصل زمني. */
export type InteractionSeverity = 'mild' | 'moderate' | 'critical';

export const severityRank: Record<InteractionSeverity, number> = { mild: 1, moderate: 2, critical: 3 };
export const severityTitles: Record<InteractionSeverity, string> = { mild: 'خفيف', moderate: 'متوسط', critical: 'حرج' };

export function maxSeverity(list: { severity: InteractionSeverity }[]): InteractionSeverity | null {
  let best: InteractionSeverity | null = null;
  for (const item of list) if (!best || severityRank[item.severity] > severityRank[best]) best = item.severity;
  return best;
}

// MARK: - الدواء المعياري

export interface DrugEntry {
  ingredient: string;
  latinIngredient: string;
  /** أسماء تجارية وعلمية بالعربية والإنجليزية (تُطابَق بعد التطبيع). */
  brands: string[];
  drugClass: DrugClass;
  timing: PreferredTiming;
  defaultInstruction: IntakeInstruction;
  /** نصيحة دافئة وقصيرة تُعرض للمريض. */
  patientTip: string;
  /** ملاحظة سريرية مختصرة لشريك الرعاية. */
  caregiverNote: string;
  /** بطاقة أضافها المستخدم بعد التعرف الذكي (لا من الكتالوج المدمج). */
  isLearned?: boolean;
  /** المصدر الرسمي الذي أُخذ منه التعريف (مثل هيئة الغذاء والدواء أو RxNorm). */
  source?: string;
  /** رابط المصدر للتحقق. */
  sourceURL?: string;
  /** تاريخ التحقق ISO. */
  verifiedAt?: string;
  /** هل الفئة الدوائية من مصدر رسمي (الكتالوج أو ATC)؟ وإلا فهي غير محددة ولا تُستخدم في التعارضات. */
  isClassVerified?: boolean;
}

export interface NormalizedDrug {
  inputName: string;
  entry: DrugEntry | null;
  strength: string | null;
}

export function displayIngredient(drug: NormalizedDrug): string | null {
  if (!drug.entry) return null;
  return drug.strength ? `${drug.entry.ingredient} ${drug.strength}` : drug.entry.ingredient;
}

export interface DrugMatch {
  entry: DrugEntry;
  matchedBrand: string;
  /** من ٠ إلى ١٠٠. */
  score: number;
}

export const CONFIDENT_SCORE = 85;
export const MINIMUM_SCORE = 60;

export const isConfident = (match: DrugMatch) => match.score >= CONFIDENT_SCORE;

export interface DrugInteraction {
  otherName: string;
  severity: InteractionSeverity;
  note: string;
  gapHours?: number;
}

// MARK: - التطبيع

const unitTokens = new Set([
  'ملغ', 'مجم', 'ملجم', 'mg', 'مكغ', 'mcg', 'ميكروغرام', 'وحده', 'iu', 'مل', 'ml',
  'حبه', 'حبوب', 'قرص', 'اقراص', 'كبسوله', 'كبسولات', 'شراب', 'بخاخ', 'امبول', 'حقن', 'نقط',
  'tab', 'tabs', 'tablet', 'tablets', 'cap', 'caps', 'capsule', 'capsules', 'syrup', 'spray', 'inj', 'drops',
]);

const isDigit = (c: string) => /^\p{Nd}$/u.test(c);
const isLetter = (c: string) => /^\p{L}$/u.test(c);

/** يوحّد النص للمطابقة: حروف صغيرة، أرقام غربية، إزالة التشكيل والتطويل وتوحيد الألف والتاء المربوطة. */
export function normalizedKey(text: string): string {
  let result = '';
  for (const ch of text.toLowerCase()) {
    const code = ch.codePointAt(0) ?? 0;
    if ((code >= 0x064b && code <= 0x0652) || code === 0x0640) continue;
    if (ch === 'أ' || ch === 'إ' || ch === 'آ') result += 'ا';
    else if (ch === 'ة') result += 'ه';
    else if (ch === 'ى') result += 'ي';
    else if (isDigit(ch)) {
      const arabicIndex = '٠١٢٣٤٥٦٧٨٩'.indexOf(ch);
      const persianIndex = '۰۱۲۳۴۵۶۷۸۹'.indexOf(ch);
      result += arabicIndex >= 0 ? String(arabicIndex) : persianIndex >= 0 ? String(persianIndex) : ch;
    } else result += ch;
  }
  return result.replace(/ {2}/g, ' ');
}

/** توحيد صوتي للمقارنة المتسامحة: الحروف التي تتبادل في تعريب الأسماء الأجنبية، والمقابلات اللاتينية. */
function phoneticFold(key: string): string {
  const chars = [...key];
  let result = '';
  let previous: string | null = null;
  for (let i = 0; i < chars.length; i++) {
    const c = chars[i];
    const next = i + 1 < chars.length ? chars[i + 1] : null;
    let mapped: string;
    switch (c) {
      case 'غ': case 'ق': case 'گ': mapped = 'ج'; break;
      case 'ذ': case 'ظ': case 'ز': case 'ث': case 'ص': mapped = 'س'; break;
      case 'ض': mapped = 'د'; break;
      case 'ط': mapped = 'ت'; break;
      case 'ؤ': mapped = 'و'; break;
      case 'ئ': case 'ى': mapped = 'ي'; break;
      case 'ء': mapped = ''; break;
      case 'ڤ': mapped = 'ف'; break;
      case 'پ': mapped = 'ب'; break;
      case 'ه': mapped = next === null ? '' : 'ه'; break;
      case 'c': case 'q': mapped = 'k'; break;
      case 'y': mapped = 'i'; break;
      case 'x': mapped = 'ks'; break;
      case 'p':
        if (next === 'h') { mapped = 'f'; i++; } else mapped = 'p';
        break;
      case '-': case "'": case '’': mapped = ''; break;
      default: mapped = c;
    }
    for (const m of mapped) {
      if (m !== previous) { result += m; previous = m; }
    }
  }
  return result;
}

/** مسافة ليفنشتاين مع إيقاف مبكر عند تجاوز الحد. */
export function editDistance(a: string, b: string, limit = Number.MAX_SAFE_INTEGER): number {
  const x = [...a], y = [...b];
  if (!x.length) return y.length;
  if (!y.length) return x.length;
  let previous = Array.from({ length: y.length + 1 }, (_, i) => i);
  let current = new Array<number>(y.length + 1).fill(0);
  for (let i = 1; i <= x.length; i++) {
    current[0] = i;
    let rowMinimum = i;
    for (let j = 1; j <= y.length; j++) {
      const cost = x[i - 1] === y[j - 1] ? 0 : 1;
      current[j] = Math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost);
      rowMinimum = Math.min(rowMinimum, current[j]);
    }
    if (rowMinimum > limit) return limit + 1;
    [previous, current] = [current, previous];
  }
  return previous[y.length];
}

/** هل تنتج الكلمة القصيرة من الطويلة بحذف حروف مد أو علة فقط. */
function isVowelReduction(short: string, long: string): boolean {
  const s = [...short], l = [...long];
  if (s.length >= l.length) return false;
  const vowels = new Set(['ا', 'و', 'ي', 'a', 'e', 'i', 'o', 'u']);
  let si = 0;
  for (const ch of l) {
    if (si < s.length && s[si] === ch) si++;
    else if (!vowels.has(ch)) return false;
  }
  return si === s.length;
}

function containsWholeWord(needle: string, haystack: string): boolean {
  let from = 0;
  const needleLength = [...needle].length;
  while (true) {
    const index = haystack.indexOf(needle, from);
    if (index < 0) return false;
    const before = index === 0 ? null : haystack[index - 1];
    const afterIndex = index + needle.length;
    const after = afterIndex >= haystack.length ? null : haystack[afterIndex];
    const startsWord = before === null || !isLetter(before);
    const endsWord = after === null || !isLetter(after) || needleLength >= 5;
    if (startsWord && endsWord) return true;
    from = afterIndex;
  }
}

const isNumeric = (token: string) => [...token].every((c) => isDigit(c) || c === '.');

function searchTokens(key: string): string[] {
  return key
    .split(/[ ،,/()]/)
    .filter((token) => [...token].length >= 2 && !unitTokens.has(token) && !isNumeric(token));
}

/** الاسم التجاري وحده كما كتبه المستخدم، دون التركيز والصيغة («بنادول ٥٠٠ ملغ أقراص» ← «بنادول»). */
export function brandName(name: string): string {
  const tokens = name.split(/[\s،,()/]+/).filter(Boolean);
  const kept = tokens.filter((token) => {
    const key = normalizedKey(token);
    const withoutDigits = [...key].filter((c) => !isDigit(c) && c !== '.' && c !== ',').join('');
    if (!key || unitTokens.has(key) || unitTokens.has(withoutDigits)) return false;
    return ![...key].every((c) => isDigit(c) || c === '.' || c === ',');
  });
  return kept.join(' ').trim();
}

/** يستخرج التركيز مثل «٥ ملغ» أو «500mg» ويعيده بصيغة موحدة. */
function extractStrength(name: string): string | null {
  const key = normalizedKey(name);
  const match = /(\d+(?:[.,]\d+)?)\s*(ملغ|مجم|ملجم|mg|مكغ|mcg|ميكروغرام|وحده|iu|مل|ml)/.exec(key);
  if (!match) return null;
  const rawUnit = match[2];
  let unit: string;
  if (['mg', 'مجم', 'ملجم', 'ملغ'].includes(rawUnit)) unit = 'ملغ';
  else if (['mcg', 'مكغ', 'ميكروغرام'].includes(rawUnit)) unit = 'مكغ';
  else if (['iu', 'وحده'].includes(rawUnit)) unit = 'وحدة';
  else unit = 'مل';
  return `${match[1]} ${unit}`;
}

function matchScore(inputKey: string, tokens: string[], brandKey: string): number {
  const brandIsPhrase = brandKey.includes(' ');
  const brandLength = [...brandKey].length;

  if (brandLength >= 3 || brandIsPhrase) {
    if (containsWholeWord(brandKey, inputKey)) return 100;
  } else if (tokens.includes(brandKey)) {
    return 100;
  }

  if (brandIsPhrase) {
    const foldedBrand = cachedFoldedBrandKey(brandKey);
    const foldedInput = phoneticFold(inputKey);
    if (foldedInput === foldedBrand) return 90;
    if ([...foldedInput].length >= 4 && foldedBrand.startsWith(foldedInput)) return 75;
    return 0;
  }

  let best = 0;
  const foldedBrand = cachedFoldedBrandKey(brandKey);
  for (const token of tokens) {
    const tokenLength = [...token].length;
    if (tokenLength >= 3 && brandKey.startsWith(token)) best = Math.max(best, 80);
    if (brandLength >= 5 && token.startsWith(brandKey)) best = Math.max(best, 85);

    const foldedToken = phoneticFold(token);
    const foldedTokenLength = [...foldedToken].length;
    const foldedBrandLength = [...foldedBrand].length;
    if (foldedToken === foldedBrand) { best = Math.max(best, 90); continue; }
    if (foldedTokenLength >= 4 && foldedBrand.startsWith(foldedToken)) best = Math.max(best, 75);

    if (tokenLength >= 4 && (isVowelReduction(foldedToken, foldedBrand) || isVowelReduction(foldedBrand, foldedToken))) {
      best = Math.max(best, Math.abs(foldedTokenLength - foldedBrandLength) === 1 ? 85 : 80);
      continue;
    }

    const allowed = foldedTokenLength <= 4 ? 0 : foldedTokenLength <= 7 ? 1 : 2;
    if (allowed === 0 || Math.abs(foldedTokenLength - foldedBrandLength) > allowed) continue;
    const distance = editDistance(foldedToken, foldedBrand, allowed);
    if (distance > allowed) continue;
    best = Math.max(best, distance === 1 ? 70 : 60);
  }
  return best;
}

// MARK: - الأدوية المتعلَّمة

const LEARNED_KEY = 'jorah.learnedDrugs';
let learnedEntries: DrugEntry[] = [];
let learnedVersion = 0;
const listeners = new Set<() => void>();

/** يرتفع مع كل تعديل على الكتالوج المتعلَّم؛ تستخدمه الشاشات لإعادة التحليل. */
export const catalogVersion = () => learnedVersion;
export function subscribeCatalog(listener: () => void): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

function notify() {
  learnedVersion += 1;
  listeners.forEach((listener) => listener());
}

/** يحمّل البطاقات المتعلَّمة من القرص (يُستدعى مرة عند الإقلاع). */
export async function loadLearnedEntries(): Promise<void> {
  try {
    const saved = await AsyncStorage.getItem(LEARNED_KEY);
    if (saved) {
      learnedEntries = JSON.parse(saved) as DrugEntry[];
      notify();
    }
  } catch {
    learnedEntries = [];
  }
}

function persistLearned() {
  AsyncStorage.setItem(LEARNED_KEY, JSON.stringify(learnedEntries)).catch(() => undefined);
}

export const getLearnedEntries = () => learnedEntries;

/** يحفظ بطاقة متعلَّمة. إن كانت المادة متعلَّمة من قبل تُضاف الأسماء التجارية الجديدة إليها فقط. */
export function learn(entryToLearn: DrugEntry): void {
  const learned = { ...entryToLearn, isLearned: true };
  const index = learnedEntries.findIndex((e) => e.latinIngredient === entryToLearn.latinIngredient);
  if (index >= 0) {
    const merged = learnedEntries[index];
    const existingKeys = new Set(merged.brands.map(normalizedKey));
    merged.brands = [...merged.brands, ...entryToLearn.brands.filter((b) => !existingKeys.has(normalizedKey(b)))];
    learnedEntries = learnedEntries.map((e, i) => (i === index ? { ...merged } : e));
  } else {
    learnedEntries = [...learnedEntries, learned];
  }
  persistLearned();
  notify();
}

export function forget(latinIngredient: string): void {
  learnedEntries = learnedEntries.filter((e) => e.latinIngredient !== latinIngredient);
  persistLearned();
  notify();
}

// MARK: - المطابقة

/** الكتالوج المدمج (الأدوية المسجلة ثم مكملات رونزاك من موقعها الرسمي) مع ما تعلّمه التطبيق من المستخدم. */
export const allEntries = (): DrugEntry[] => [...entries, ...ronzacEntries, ...learnedEntries];

/** مفاتيح الأسماء التجارية ثابتة، فتُحسب مرة واحدة بدل إعادة حسابها لكل دواء مع كل حرف يُكتب. */
const brandKeyCache = new Map<string, string>();
const foldedBrandKeyCache = new Map<string, string>();

function cachedBrandKey(brand: string): string {
  let key = brandKeyCache.get(brand);
  if (key === undefined) {
    key = normalizedKey(brand);
    brandKeyCache.set(brand, key);
  }
  return key;
}

function cachedFoldedBrandKey(brandKey: string): string {
  let folded = foldedBrandKeyCache.get(brandKey);
  if (folded === undefined) {
    folded = phoneticFold(brandKey);
    foldedBrandKeyCache.set(brandKey, folded);
  }
  return folded;
}

/** المرشّحون الأقرب للنص المكتوب مرتبين بالثقة. */
export function matches(name: string, limit = 4): DrugMatch[] {
  const inputKey = normalizedKey(name).trim();
  const tokens = searchTokens(inputKey);
  if (!tokens.length) return [];

  const bestByIngredient = new Map<string, DrugMatch>();
  for (const candidate of allEntries()) {
    let best: { brand: string; score: number; length: number } | null = null;
    for (const brand of candidate.brands) {
      const brandKey = cachedBrandKey(brand);
      if (!brandKey) continue;
      const score = matchScore(inputKey, tokens, brandKey);
      const length = [...brandKey].length;
      if (score > (best?.score ?? 0) || (best && score === best.score && length > best.length)) best = { brand, score, length };
    }
    if (best && best.score >= MINIMUM_SCORE) {
      const existing = bestByIngredient.get(candidate.latinIngredient);
      if (existing && existing.score >= best.score) continue;
      bestByIngredient.set(candidate.latinIngredient, { entry: candidate, matchedBrand: best.brand, score: best.score });
    }
  }
  return [...bestByIngredient.values()]
    .sort((lhs, rhs) => (lhs.score !== rhs.score ? rhs.score - lhs.score : [...normalizedKey(rhs.matchedBrand)].length - [...normalizedKey(lhs.matchedBrand)].length))
    .slice(0, limit);
}

/** يحوّل الاسم كما كُتب على العبوة إلى بطاقة معيارية؛ الأسماء غير المعروفة تبقى دون بطاقة. */
export function normalize(name: string): NormalizedDrug {
  const confident = matches(name, 1).find(isConfident);
  return { inputName: name, entry: confident?.entry ?? null, strength: extractStrength(name) };
}

export const entryFor = (name: string): DrugEntry | null => normalize(name).entry;

/** النصيحة المبسطة للمريض: من الكتالوج إن عُرف الدواء، وإلا من طريقة التناول المختارة. */
export function patientTip(name: string, instruction: IntakeInstruction): string {
  const found = entryFor(name);
  if (found) return found.patientTip;
  switch (instruction) {
    case 'none': return 'خذها مع كوب ماء كامل.';
    case 'withFood': return 'خذها مع الأكل مباشرة.';
    case 'beforeFood': return 'خذها قبل الأكل بنصف ساعة.';
    case 'emptyStomach': return 'خذها على معدة فارغة قبل الإفطار.';
    case 'beforeSleep': return 'خذها قبل النوم مباشرة مع كوب ماء.';
  }
}

// MARK: - التداخلات

type RuleSide = { kind: 'class'; value: DrugClass } | { kind: 'ingredient'; value: string };

interface Rule {
  a: RuleSide;
  b: RuleSide;
  severity: InteractionSeverity;
  note: string;
  gapHours?: number;
}

const sideMatches = (side: RuleSide, e: DrugEntry) => (side.kind === 'class' ? e.drugClass === side.value : e.latinIngredient === side.value);
const ruleMatches = (rule: Rule, x: DrugEntry, y: DrugEntry) =>
  (sideMatches(rule.a, x) && sideMatches(rule.b, y)) || (sideMatches(rule.a, y) && sideMatches(rule.b, x));

/** كل التعارضات بين دواء جديد وقائمة الأدوية الحالية، مرتبة من الأشد. */
export function interactions(name: string, others: string[]): DrugInteraction[] {
  const found = entryFor(name);
  if (!found) return [];
  const result: DrugInteraction[] = [];
  for (const other of others) {
    if (normalizedKey(other) === normalizedKey(name)) continue;
    const otherEntry = entryFor(other);
    if (!otherEntry) continue;
    const rule = rules.find((r) => ruleMatches(r, found, otherEntry));
    if (rule) result.push({ otherName: other, severity: rule.severity, note: rule.note, ...(rule.gapHours ? { gapHours: rule.gapHours } : {}) });
  }
  return result.sort((a, b) => severityRank[b.severity] - severityRank[a.severity]);
}

/** تحذيرات مرتبطة بحالة المريض نفسه (الزهايمر، الكلى، الربو…) وليس بدواء آخر. */
export function contextWarnings(name: string, profile: MedicalProfile | null | undefined): DrugInteraction[] {
  const found = entryFor(name);
  if (!found || !profile) return [];
  const warnings: DrugInteraction[] = [];
  const conditions = profile.conditions ?? [];
  const cls = found.drugClass;
  const add = (otherName: string, severity: InteractionSeverity, note: string) => warnings.push({ otherName, severity, note });
  const isAlzheimer = Boolean(profile.isAlzheimerModeEnabled) || conditions.includes('alzheimer');
  if (isAlzheimer) {
    switch (cls) {
      case 'anticholinergic': add('الزهايمر', 'critical', 'مضادات الكولين تزيد التشوش وفقدان الذاكرة وتُضعف أدوية الزهايمر. راجع الطبيب قبل الجدولة.'); break;
      case 'tricyclic': add('الزهايمر', 'critical', 'مضادات الاكتئاب ثلاثية الحلقات شديدة التأثير المضاد للكولين وتزيد التشوش. يُفضَّل بديل أحدث بعد مراجعة الطبيب.'); break;
      case 'benzodiazepine': case 'firstGenAntihistamine': case 'zDrug':
        add('الزهايمر', 'moderate', 'قد يزيد النعاس والتشوش وخطر السقوط لدى مرضى الزهايمر. يُفضَّل البديل الأحدث أو أقل جرعة.'); break;
      case 'antipsychotic': add('الزهايمر', 'moderate', 'مضادات الذهان لدى مرضى الخرف ترفع خطر الجلطة والوفاة؛ تُستخدم بأقل جرعة ولأقصر مدة بإشراف الطبيب.'); break;
      case 'opioid': add('الزهايمر', 'moderate', 'المسكّنات الأفيونية تزيد التشوش والإمساك وخطر السقوط؛ تُراقَب عن قرب.'); break;
      case 'gabapentinoid': add('الزهايمر', 'mild', 'قد يسبب دوخة ونعاساً؛ يُبدأ بجرعة صغيرة ويُراقَب السقوط.'); break;
      default: break;
    }
  }
  if (conditions.includes('kidney')) {
    switch (cls) {
      case 'nsaid': add('الكلى', 'moderate', 'مسكّنات الالتهاب تُجهد الكلى؛ يُفضَّل الباراسيتامول بعد استشارة الطبيب.'); break;
      case 'biguanide': add('الكلى', 'moderate', 'الميتفورمين يحتاج تعديل الجرعة أو الإيقاف مع ضعف الكلى؛ يُراجع الطبيب.'); break;
      case 'potassium': case 'potassiumSparingDiuretic': add('الكلى', 'moderate', 'خطر ارتفاع البوتاسيوم أعلى مع ضعف الكلى؛ يُراقَب بالتحليل.'); break;
      case 'sglt2Inhibitor': case 'cardiacGlycoside': case 'nmdaAntagonist': case 'gabapentinoid':
        add('الكلى', 'mild', 'تُعدَّل الجرعة حسب وظائف الكلى؛ تأكد أن الطبيب على علم بالحالة.'); break;
      default: break;
    }
  }
  if (conditions.includes('asthma')) {
    if (cls === 'betaBlocker') add('الربو', 'moderate', 'حاصرات بيتا قد تضيّق الشعب الهوائية لدى مرضى الربو.');
    if (cls === 'nsaid') add('الربو', 'mild', 'مسكّنات الالتهاب قد تثير نوبة ربو لدى بعض المرضى؛ راقب التنفس بعد الجرعة الأولى.');
  }
  if ((conditions.includes('hypertension') || conditions.includes('heart')) && cls === 'decongestant') {
    add('الضغط والقلب', 'moderate', 'مزيلات الاحتقان ترفع الضغط والنبض؛ يُفضَّل بديل دون سودوإيفيدرين.');
  }
  if (conditions.includes('heart') && cls === 'nsaid') {
    add('القلب', 'moderate', 'مسكّنات الالتهاب تحبس السوائل وترفع الضغط وتزيد خطر النوبات القلبية.');
  }
  if (conditions.includes('diabetes') && cls === 'corticosteroid') {
    add('السكري', 'moderate', 'الكورتيزون يرفع السكر بوضوح؛ يُراقَب السكر يومياً خلال العلاج.');
  }
  if (profile.ageGroup === 'over60') {
    switch (cls) {
      case 'sulfonylurea': add('كبار السن', 'mild', 'خطر هبوط السكر أعلى بعد الستين؛ لا تؤخذ دون وجبة.'); break;
      case 'benzodiazepine': case 'zDrug': case 'firstGenAntihistamine': case 'tricyclic':
        if (!isAlzheimer) add('كبار السن', 'mild', 'من الأدوية التي يُنصح بتجنبها بعد الستين لخطر السقوط والتشوش؛ راجع البديل مع الطبيب.');
        break;
      case 'nsaid':
        if (!conditions.includes('kidney') && !conditions.includes('heart')) add('كبار السن', 'mild', 'يُستخدم لأقصر مدة وبأقل جرعة بعد الستين حمايةً للمعدة والكلى.');
        break;
      default: break;
    }
  }
  return warnings;
}

// MARK: - التوقيت والتعليمات الافتراضية من الفئة (للبطاقات المتعلَّمة)

export function suggestedTiming(cls: DrugClass): PreferredTiming {
  switch (cls) {
    case 'statin': return 'evening';
    case 'protonPumpInhibitor': case 'thyroid': case 'iron': case 'bisphosphonate': case 'diuretic': case 'aceInhibitor': case 'arb': case 'betaBlocker':
    case 'sulfonylurea': case 'ssri': case 'snri': case 'corticosteroid': case 'dpp4Inhibitor': case 'sglt2Inhibitor': case 'otherAntihypertensive':
      return 'morning';
    case 'benzodiazepine': case 'zDrug': case 'firstGenAntihistamine': case 'tricyclic': case 'cholinesteraseInhibitor': return 'bedtime';
    case 'nsaid': case 'biguanide': case 'insulin': case 'calcium': case 'vitaminD': case 'omega3': case 'mineral': case 'supplement': case 'levodopa': case 'glp1Agonist':
      return 'withMeals';
    default: return 'anyTime';
  }
}

export function suggestedInstruction(cls: DrugClass): IntakeInstruction {
  switch (cls) {
    case 'protonPumpInhibitor': case 'thyroid': case 'iron': case 'bisphosphonate': return 'emptyStomach';
    case 'nsaid': case 'biguanide': case 'calcium': case 'vitaminD': case 'omega3': case 'mineral': case 'supplement': case 'corticosteroid': return 'withFood';
    case 'sulfonylurea': case 'insulin': case 'levodopa': return 'beforeFood';
    case 'benzodiazepine': case 'zDrug': case 'firstGenAntihistamine': case 'tricyclic': return 'beforeSleep';
    default: return 'none';
  }
}

// MARK: - التعرف الذكي (DrugLookupService)

export type LookupSource = 'sfda' | 'ronzac' | 'rxNorm';

export const lookupSourceTitles: Record<LookupSource, string> = {
  sfda: 'قائمة الأدوية البشرية لهيئة الغذاء والدواء',
  ronzac: RONZAC_SOURCE_TITLE,
  rxNorm: 'قاعدة RxNorm الدوائية',
};

export const lookupSourceURLs: Record<LookupSource, string> = {
  sfda: 'https://www.sfda.gov.sa/ar/drugs-list',
  ronzac: RONZAC_SOURCE_URL,
  rxNorm: 'https://rxnav.nlm.nih.gov/',
};

export interface DrugLookupResult {
  brandName: string;
  latinIngredient: string;
  arabicIngredient: string;
  drugClass: DrugClass;
  confidence: number;
  source: LookupSource;
  patientTip: string | null;
  caregiverNote: string | null;
  /** رابط صفحة المصدر التي أُخذت منها البيانات. */
  sourceURL?: string;
  /** الاسم التجاري العربي كما سجّلته الهيئة. */
  arabicBrand?: string;
  /** التركيز والشكل الصيدلاني كما سجّلتهما الهيئة. */
  strength?: string;
  dosageForm?: string;
  /** هل الفئة الدوائية موثّقة (من الكتالوج أو من رمز ATC رسمي)؟ */
  isClassVerified: boolean;
  /** البطاقة الموثّقة في الكتالوج لهذه المادة إن وُجدت؛ تُستعار منها الفئة والنصائح السريرية. */
  catalogEntry?: DrugEntry;
}

export class LookupError extends Error {
  constructor(public readonly code: 'notFound' | 'offline') {
    super(code === 'notFound' ? 'لم نتعرف على هذا الاسم.' : 'تعذّر الاتصال بقاعدة الأدوية. تحقق من الإنترنت ثم أعد المحاولة.');
  }
}

/** ذكاء Apple على الجهاز غير متوفر على أندرويد. */
export const isOnDeviceIntelligenceAvailable = false;

export const hasLatinLetters = (text: string) => /[a-zA-Z]/.test(text);

/** بطاقة كتالوج جاهزة للحفظ من نتيجة التعرف، بتوقيت وتعليمات مشتقة من الفئة. */
export function makeEntry(result: DrugLookupResult): DrugEntry {
  const brands: string[] = [];
  for (const brand of [result.brandName, result.arabicBrand, result.latinIngredient, result.arabicIngredient]) {
    if (!brand) continue;
    const key = normalizedKey(brand);
    if (!brands.some((b) => normalizedKey(b) === key)) brands.push(brand);
  }
  const registered = result.source === 'sfda'
    ? `مسجل لدى هيئة الغذاء والدواء${result.arabicBrand ? ` باسم «${result.arabicBrand}»` : ''}${result.strength ? `، التركيز ${result.strength}` : ''}${result.dosageForm ? `، ${result.dosageForm}` : ''}.`
    : '';
  // المادة موجودة في الكتالوج الموثّق: تُستعار بطاقتها كاملة (الفئة والتوقيت والنصائح السريرية) ويُضاف الاسم الجديد فقط.
  if (result.catalogEntry) {
    const base = result.catalogEntry;
    return {
      ...base,
      brands,
      caregiverNote: registered ? `${base.caregiverNote} ${registered}` : base.caregiverNote,
      isLearned: true,
      source: lookupSourceTitles[result.source],
      sourceURL: result.sourceURL ?? lookupSourceURLs[result.source],
      verifiedAt: new Date().toISOString(),
      isClassVerified: true,
    };
  }
  const instruction = suggestedInstruction(result.drugClass);
  // لا تأليف: الفئة إما موثّقة برمز ATC رسمي أو تُعلن صراحة أنها غير محددة، والنصيحة عامة مشتقة من طريقة التناول فقط.
  const classText = result.isClassVerified
    ? `الفئة ${drugClassTitles[result.drugClass]} وفق تصنيف ATC في ${lookupSourceTitles.rxNorm}.`
    : 'الفئة الدوائية غير محددة بعد (لم تتوفر في المصادر الرسمية)، فلا تُحسب التعارضات لهذا الدواء؛ راجع الصيدلي.';
  return {
    ingredient: result.arabicIngredient,
    latinIngredient: result.latinIngredient,
    brands,
    drugClass: result.isClassVerified ? result.drugClass : 'otherMedication',
    timing: result.isClassVerified ? suggestedTiming(result.drugClass) : 'anyTime',
    defaultInstruction: result.isClassVerified ? instruction : 'none',
    patientTip: result.patientTip ?? patientTip('', result.isClassVerified ? instruction : 'none'),
    caregiverNote: result.caregiverNote ?? [`تعريف من ${lookupSourceTitles[result.source]}.`, registered, classText, 'تحقق من الصيدلي عند أول صرف.'].filter(Boolean).join(' '),
    isLearned: true,
    source: lookupSourceTitles[result.source],
    sourceURL: result.sourceURL ?? lookupSourceURLs[result.source],
    verifiedAt: new Date().toISOString(),
    isClassVerified: result.isClassVerified,
  };
}

/** يحفظ نتيجة تعرف موثّقة في الكتالوج المتعلَّم ويعيد البطاقة. */
export function learnFromLookup(result: DrugLookupResult): DrugEntry {
  const entry = makeEntry(result);
  learn(entry);
  return entry;
}

/**
 * يتعرف على الاسم من المصادر الرسمية بالترتيب: قائمة الأدوية البشرية لهيئة الغذاء والدواء (الاسم التجاري المسجل
 * في السعودية ← الاسم العلمي)، ثم الموقع الرسمي لرونزاك للمكملات الغذائية (يفهم العربية والإنجليزية)، ثم RxNorm
 * (المادة الفعالة وتصنيف ATC). لا يؤلّف شيئاً: ما لا يُعثر عليه يُرمى notFound.
 * قائمة الهيئة وRxNorm تبحثان بالاسم اللاتيني كما هو مطبوع على العبوة؛ موقع رونزاك يقبل الاسم العربي أيضاً.
 */
export async function lookupDrug(rawName: string, signal?: AbortSignal): Promise<DrugLookupResult> {
  const brand = brandName(rawName);
  if ([...brand].length < 2) throw new LookupError('notFound');
  const latin = hasLatinLetters(brand);
  let offline = false;
  if (latin) {
    try {
      const official = await sfdaLookup(brand, signal);
      if (official) return official;
    } catch (error) {
      if ((error as Error)?.name === 'AbortError') throw error;
      offline = true;
    }
  }
  try {
    const supplement = await ronzacLookup(brand, signal);
    if (supplement) return supplement;
  } catch (error) {
    if ((error as Error)?.name === 'AbortError') throw error;
    offline = true;
  }
  if (!latin) throw new LookupError(offline ? 'offline' : 'notFound');
  try {
    const result = await rxNormLookup(brand, signal);
    if (result) return result;
  } catch (error) {
    if (error instanceof LookupError && error.code === 'notFound') throw error;
    if ((error as Error)?.name === 'AbortError') throw error;
    offline = true;
  }
  throw new LookupError(offline ? 'offline' : 'notFound');
}

// MARK: - قائمة الأدوية البشرية لهيئة الغذاء والدواء (المرجع الرسمي السعودي)

const SFDA_LIST_URL = 'https://www.sfda.gov.sa/ar/drugs-list';

/** أملاح وصيغ تُحذف من الاسم العلمي للوصول إلى المادة الفعالة (AMLODIPINE BESILATE ← amlodipine). */
const SALT_WORDS = new Set([
  'hydrochloride', 'hcl', 'besilate', 'besylate', 'mesilate', 'mesylate', 'maleate', 'succinate', 'tartrate', 'fumarate', 'citrate', 'sulfate', 'sulphate',
  'acetate', 'phosphate', 'sodium', 'potassium', 'calcium', 'magnesium', 'trihydrate', 'monohydrate', 'dihydrate', 'sesquihydrate', 'anhydrous', 'hemihydrate',
  'bromide', 'hydrobromide', 'tosylate', 'medoxomil', 'cilexetil', 'arginine', 'axetil', 'pivoxil', 'etexilate', 'benzoate', 'lactate', 'oxalate', 'dipropionate',
  'propionate', 'valerate', 'furoate', 'micronized', 'base', 'free', 'as', 'bp', 'usp', 'ph', 'eur',
]);

export interface SFDARegistration {
  scientificName: string;
  tradeName: string;
  strength: string;
  dosageForm: string;
  detailURL: string | null;
}

/** يحوّل الاسم العلمي للهيئة إلى مادة فعالة بصيغة الكتالوج اللاتينية؛ التركيبات تُفصل بـ «/». */
export function latinIngredientFromScientific(scientific: string): string {
  const known = new Set(allEntries().map((e) => e.latinIngredient));
  const parts = scientific
    .toLowerCase()
    .split(/[,+]|\s+and\s+/)
    .map((part) => {
      const full = part.replace(/[()]/g, ' ').replace(/\s+/g, ' ').trim();
      // «potassium chloride» و«sodium bicarbonate» مواد بحد ذاتها في الكتالوج، فلا تُحذف أملاحها.
      if (known.has(full)) return full;
      const words = full.split(' ').filter(Boolean);
      const kept = words.filter((w) => !SALT_WORDS.has(w));
      return (kept.length ? kept : words).join(' ').trim();
    })
    .filter(Boolean);
  return parts.join('/');
}

/** يقرأ صفوف جدول القائمة الرسمية (الاسم العلمي، الاسم التجاري، التركيز، الشكل الصيدلاني، التفاصيل). */
export function parseSFDAList(html: string): SFDARegistration[] {
  const decode = (text: string) =>
    text.replace(/<[^>]+>/g, ' ').replace(/&quot;/g, '"').replace(/&amp;/g, '&').replace(/&#039;/g, "'").replace(/&nbsp;|\u00a0/g, ' ').replace(/\s+/g, ' ').trim();
  const rows: SFDARegistration[] = [];
  for (const row of html.matchAll(/<tr[^>]*>([\s\S]*?)<\/tr>/g)) {
    const cells = [...row[1].matchAll(/<td[^>]*>([\s\S]*?)<\/td>/g)].map((c) => c[1]);
    if (cells.length < 4) continue;
    const scientificName = decode(cells[0]);
    const tradeName = decode(cells[1]);
    if (!scientificName || !tradeName) continue;
    const href = cells[5] ? /href="([^"]+)"/.exec(cells[5])?.[1] : undefined;
    rows.push({
      scientificName,
      tradeName,
      strength: decode(cells[2]),
      dosageForm: decode(cells[3]),
      detailURL: href ? `https://www.sfda.gov.sa${href.replace(/&amp;/g, '&')}` : null,
    });
  }
  return rows;
}

/** يختار التسجيلة الأقرب للاسم المكتوب: أول صف اسمه التجاري يحوي الاسم، وإلا أول صف. */
function pickRegistration(brand: string, rows: SFDARegistration[]): SFDARegistration | null {
  if (!rows.length) return null;
  const key = normalizedKey(brand);
  return rows.find((r) => normalizedKey(r.tradeName).includes(key)) ?? rows[0];
}

async function sfdaLookup(brand: string, signal?: AbortSignal): Promise<DrugLookupResult | null> {
  if (Platform.OS === 'web') return null; // المتصفح يمنع جلب موقع خارجي (CORS).
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 12000);
  const onAbort = () => controller.abort();
  signal?.addEventListener('abort', onAbort);
  let html: string;
  try {
    const response = await fetch(`${SFDA_LIST_URL}?TradeName=${encodeURIComponent(brand)}`, { headers: { 'Accept-Language': 'ar', Accept: 'text/html' }, signal: controller.signal });
    if (!response.ok) throw new LookupError('offline');
    html = await response.text();
  } finally {
    clearTimeout(timer);
    signal?.removeEventListener('abort', onAbort);
  }
  const registration = pickRegistration(brand, parseSFDAList(html));
  if (!registration) return null;
  const latin = latinIngredientFromScientific(registration.scientificName);
  if (!latin) return null;
  const sourceURL = `${SFDA_LIST_URL}?TradeName=${encodeURIComponent(brand)}`;
  const base = { brandName: brand, sourceURL, arabicBrand: registration.tradeName, strength: registration.strength, dosageForm: registration.dosageForm, source: 'sfda' as const };
  // المادة في الكتالوج الموثّق: الفئة والنصائح من بطاقته، والاسم التجاري الجديد من الهيئة.
  const catalogEntry = allEntries().find((e) => !e.isLearned && (e.latinIngredient === latin || e.latinIngredient === latin.replace(/\//g, '-')));
  if (catalogEntry) {
    return { ...base, latinIngredient: catalogEntry.latinIngredient, arabicIngredient: catalogEntry.ingredient, drugClass: catalogEntry.drugClass, confidence: 95, patientTip: null, caregiverNote: null, isClassVerified: true, catalogEntry };
  }
  // المادة غير معروفة في الكتالوج: الفئة من تصنيف ATC الرسمي عبر RxNorm إن توفرت، وإلا تُعلن غير محددة.
  let drugClass: DrugClass = 'otherMedication';
  let isClassVerified = false;
  try {
    const first = latin.split('/')[0];
    const candidate = await rxNormCandidate(first, signal);
    if (candidate) {
      const codes = await rxNormATCCodes(candidate.rxcui, signal);
      if (codes.length) {
        drugClass = drugClassFromATC(codes);
        isClassVerified = true;
      }
    }
  } catch {
    // RxNorm اختياري هنا؛ غيابه لا يلغي التسجيلة الرسمية.
  }
  const scientific = registration.scientificName.toLowerCase();
  return {
    ...base,
    latinIngredient: latin,
    arabicIngredient: scientific.split(/[,+]/).map((p) => capitalize(p.trim())).join(' / '),
    drugClass,
    confidence: 90,
    patientTip: null,
    caregiverNote: null,
    isClassVerified,
  };
}

const RXNORM_BASE = 'https://rxnav.nlm.nih.gov/REST/';

async function fetchJSON<T>(path: string, query: Record<string, string>, signal?: AbortSignal): Promise<T> {
  const params = new URLSearchParams(query).toString();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 12000);
  const onAbort = () => controller.abort();
  signal?.addEventListener('abort', onAbort);
  try {
    const response = await fetch(`${RXNORM_BASE}${path}?${params}`, { signal: controller.signal });
    if (!response.ok) throw new LookupError('offline');
    return (await response.json()) as T;
  } finally {
    clearTimeout(timer);
    signal?.removeEventListener('abort', onAbort);
  }
}

interface ApproximateResponse { approximateGroup?: { candidate?: { rxcui: string; name?: string }[] } }
interface RelatedResponse { relatedGroup?: { conceptGroup?: { tty?: string; conceptProperties?: { name: string }[] }[] } }
interface ClassResponse { rxclassDrugInfoList?: { rxclassDrugInfo?: { rxclassMinConceptItem: { classId: string } }[] } }

async function rxNormCandidate(brand: string, signal?: AbortSignal): Promise<{ rxcui: string; score: number } | null> {
  const response = await fetchJSON<ApproximateResponse>('approximateTerm.json', { term: brand, maxEntries: '6' }, signal);
  const wanted = brand.toLowerCase().trim();
  for (const candidate of response.approximateGroup?.candidate ?? []) {
    const name = candidate.name?.toLowerCase().trim();
    if (!name) continue;
    const firstWord = name.split(' ')[0] ?? name;
    if (name === wanted || firstWord === wanted) return { rxcui: candidate.rxcui, score: 85 };
    if (wanted.length >= 8 && name.slice(0, 3) === wanted.slice(0, 3) && editDistance(name, wanted) <= 1) return { rxcui: candidate.rxcui, score: 70 };
  }
  return null;
}

async function rxNormIngredients(rxcui: string, signal?: AbortSignal): Promise<string[]> {
  const response = await fetchJSON<RelatedResponse>(`rxcui/${rxcui}/related.json`, { tty: 'IN' }, signal);
  const names = (response.relatedGroup?.conceptGroup ?? [])
    .filter((group) => group.tty === 'IN')
    .flatMap((group) => group.conceptProperties ?? [])
    .map((property) => property.name);
  return [...new Set(names)];
}

async function rxNormATCCodes(rxcui: string, signal?: AbortSignal): Promise<string[]> {
  const response = await fetchJSON<ClassResponse>('rxclass/class/byRxcui.json', { rxcui, relaSource: 'ATC' }, signal);
  return (response.rxclassDrugInfoList?.rxclassDrugInfo ?? []).map((info) => info.rxclassMinConceptItem.classId);
}

const capitalize = (word: string) => word.replace(/\b\w/g, (c) => c.toUpperCase());

async function rxNormLookup(brand: string, signal?: AbortSignal): Promise<DrugLookupResult | null> {
  const candidate = await rxNormCandidate(brand, signal);
  if (!candidate) return null;
  const [names, atcCodes] = await Promise.all([rxNormIngredients(candidate.rxcui, signal), rxNormATCCodes(candidate.rxcui, signal).catch(() => [] as string[])]);
  if (!names.length) return null;
  return {
    brandName: brand,
    latinIngredient: names.map((n) => n.toLowerCase()).join('/'),
    arabicIngredient: names.map(capitalize).join(' / '),
    drugClass: drugClassFromATC(atcCodes),
    confidence: Math.max(50, Math.min(candidate.score, 90)),
    source: 'rxNorm',
    sourceURL: `https://mor.nlm.nih.gov/RxNav/search?searchBy=RXCUI&searchTerm=${candidate.rxcui}`,
    patientTip: null,
    caregiverNote: null,
    isClassVerified: atcCodes.length > 0,
  };
}

const atcPrefixes: [string, DrugClass][] = [
  ['C07', 'betaBlocker'], ['C08D', 'nonDihydropyridineCCB'], ['C08C', 'dihydropyridineCCB'],
  ['C09A', 'aceInhibitor'], ['C09B', 'aceInhibitor'], ['C09C', 'arb'], ['C09D', 'arb'],
  ['C03A', 'diuretic'], ['C03B', 'diuretic'], ['C03C', 'diuretic'], ['C03D', 'potassiumSparingDiuretic'],
  ['C02CA', 'alphaBlocker'], ['G04CA', 'alphaBlocker'], ['G04CB', 'fiveAlphaReductase'], ['C02', 'otherAntihypertensive'],
  ['C01AA', 'cardiacGlycoside'], ['C01B', 'antiarrhythmic'], ['C01DA', 'nitrate'], ['G04BE', 'pde5Inhibitor'], ['C01', 'otherCardiac'],
  ['C10AA', 'statin'], ['C10BA', 'statin'], ['C10AB', 'fibrate'], ['C10AX06', 'omega3'], ['C10', 'otherLipid'],
  ['B01AA', 'anticoagulant'], ['B01AE', 'anticoagulant'], ['B01AF', 'anticoagulant'], ['B01AC', 'antiplatelet'],
  ['M01A', 'nsaid'], ['N02BA', 'nsaid'], ['N02B', 'analgesic'], ['N02A', 'opioid'], ['N02CC', 'triptan'],
  ['A10BA', 'biguanide'], ['A10BB', 'sulfonylurea'], ['A10A', 'insulin'], ['A10BH', 'dpp4Inhibitor'],
  ['A10BK', 'sglt2Inhibitor'], ['A10BJ', 'glp1Agonist'], ['A10B', 'otherAntidiabetic'],
  ['A02BC', 'protonPumpInhibitor'], ['A02BA', 'h2Blocker'], ['A02A', 'antacid'], ['A06', 'laxative'],
  ['A04', 'antiemetic'], ['A03FA', 'antiemetic'], ['A02', 'otherGastro'], ['A03', 'otherGastro'], ['A07', 'otherGastro'],
  ['H03AA', 'thyroid'], ['H03B', 'antithyroid'], ['H02', 'corticosteroid'],
  ['A12AA', 'calcium'], ['B03A', 'iron'], ['A11CC', 'vitaminD'], ['A12BA', 'potassium'], ['A12', 'mineral'], ['A11', 'supplement'],
  ['N06DA', 'cholinesteraseInhibitor'], ['N06DX01', 'nmdaAntagonist'],
  ['N05BA', 'benzodiazepine'], ['N05CD', 'benzodiazepine'], ['N05CF', 'zDrug'],
  ['R06AA', 'firstGenAntihistamine'], ['R06AB', 'firstGenAntihistamine'], ['R06AD', 'firstGenAntihistamine'],
  ['R06AE', 'secondGenAntihistamine'], ['R06AX', 'secondGenAntihistamine'],
  ['G04BD', 'anticholinergic'], ['N06AB', 'ssri'], ['N06AX16', 'snri'], ['N06AX21', 'snri'], ['N06AX23', 'snri'],
  ['N06AA', 'tricyclic'], ['N06AX', 'otherAntidepressant'], ['N05A', 'antipsychotic'],
  ['N03AX12', 'gabapentinoid'], ['N03AX16', 'gabapentinoid'], ['N03A', 'anticonvulsant'],
  ['J01MA', 'fluoroquinolone'], ['J01C', 'penicillin'], ['J01FA', 'macrolide'], ['J01D', 'cephalosporin'],
  ['J01A', 'tetracycline'], ['J01', 'otherAntibiotic'], ['J02', 'antifungal'], ['J05', 'antiviral'],
  ['N04BA', 'levodopa'], ['N04BC', 'dopamineAgonist'],
  ['R03AC', 'bronchodilator'], ['R03BB', 'bronchodilator'], ['R03BA', 'inhaledCorticosteroid'], ['R03DC', 'leukotriene'],
  ['R01A', 'decongestant'], ['R01B', 'decongestant'], ['M04', 'antigout'], ['M05BA', 'bisphosphonate'], ['L04', 'immunosuppressant'],
];

function drugClassFromATC(codes: string[]): DrugClass {
  const upper = codes.map((c) => c.toUpperCase());
  let best: { length: number; cls: DrugClass } | null = null;
  for (const [prefix, cls] of atcPrefixes) {
    if (upper.some((code) => code.startsWith(prefix)) && prefix.length > (best?.length ?? 0)) best = { length: prefix.length, cls };
  }
  return best?.cls ?? 'otherMedication';
}

// MARK: - قواعد التداخل (تُطابَق في الاتجاهين)

const rules: Rule[] = [
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'antiplatelet' }, severity: 'critical', note: 'خطر نزيف مرتفع عند الجمع بين مضاد تخثر ومضاد صفائح.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'nsaid' }, severity: 'critical', note: 'مسكّنات الالتهاب مع مضاد التخثر ترفع خطر نزيف المعدة بشدة.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'nonDihydropyridineCCB' }, severity: 'critical', note: 'قد يبطئ القلب بشدة أو يسبب إحصاراً قلبياً.' },
  { a: { kind: 'class', value: 'aceInhibitor' }, b: { kind: 'class', value: 'arb' }, severity: 'critical', note: 'الجمع بينهما يرفع البوتاسيوم ويُجهد الكلى دون فائدة إضافية.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'anticholinergic' }, severity: 'critical', note: 'يُلغي كل منهما مفعول الآخر ويزيد التشوش لدى مريض الزهايمر.' },
  { a: { kind: 'class', value: 'antiplatelet' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'الإيبوبروفين يُضعف حماية الأسبرين للقلب ويزيد النزيف؛ يُفصل بينهما.', gapHours: 2 },
  { a: { kind: 'ingredient', value: 'aspirin' }, b: { kind: 'ingredient', value: 'clopidogrel' }, severity: 'moderate', note: 'مضادا صفائح معاً: مقبول بوصفة طبية لكنه يزيد خطر النزيف؛ راقب الكدمات.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'betaBlocker' }, severity: 'moderate', note: 'كلاهما يبطئ النبض؛ راقب الدوخة والإغماء.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'firstGenAntihistamine' }, severity: 'moderate', note: 'مضاد الهيستامين القديم يُضعف دواء الزهايمر ويزيد النعاس.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'المهدئ يزيد التشوش ويقلل فائدة دواء الذاكرة.' },
  { a: { kind: 'ingredient', value: 'clopidogrel' }, b: { kind: 'ingredient', value: 'omeprazole' }, severity: 'moderate', note: 'الأوميبرازول يُضعف مفعول كلوبيدوغريل؛ البانتوبرازول بديل أأمن.' },
  { a: { kind: 'ingredient', value: 'clopidogrel' }, b: { kind: 'ingredient', value: 'esomeprazole' }, severity: 'moderate', note: 'الإيزوميبرازول يُضعف مفعول كلوبيدوغريل؛ البانتوبرازول بديل أأمن.' },
  { a: { kind: 'class', value: 'aceInhibitor' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'مسكّن الالتهاب يقلل فعالية دواء الضغط ويُجهد الكلى.' },
  { a: { kind: 'class', value: 'arb' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'مسكّن الالتهاب يقلل فعالية دواء الضغط ويُجهد الكلى.' },
  { a: { kind: 'class', value: 'diuretic' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'مسكّن الالتهاب يُضعف مدرّ البول وقد يضر الكلى.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'يزيد خطر نزيف المعدة عند الجمع بينهما.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'class', value: 'antiplatelet' }, severity: 'moderate', note: 'يزيد خطر النزيف عند الجمع بينهما.' },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'calcium' }, severity: 'moderate', note: 'الكالسيوم يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'iron' }, severity: 'moderate', note: 'الحديد يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'anticoagulant' }, severity: 'moderate', note: 'المضاد الحيوي يرفع تأثير مضاد التخثر؛ قد يلزم فحص السيولة.' },
  { a: { kind: 'class', value: 'levodopa' }, b: { kind: 'class', value: 'iron' }, severity: 'moderate', note: 'الحديد يقلل امتصاص ليفودوبا؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'calcium' }, severity: 'mild', note: 'الكالسيوم يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.', gapHours: 4 },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'iron' }, severity: 'mild', note: 'الحديد يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.', gapHours: 4 },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'protonPumpInhibitor' }, severity: 'mild', note: 'قد يقل امتصاص هرمون الغدة؛ يُراقَب تحليل الغدة.' },
  { a: { kind: 'class', value: 'calcium' }, b: { kind: 'class', value: 'iron' }, severity: 'mild', note: 'يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'sulfonylurea' }, severity: 'mild', note: 'حاصر بيتا قد يخفي أعراض هبوط السكر.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'insulin' }, severity: 'mild', note: 'حاصر بيتا قد يخفي أعراض هبوط السكر.' },
  { a: { kind: 'class', value: 'nitrate' }, b: { kind: 'class', value: 'pde5Inhibitor' }, severity: 'critical', note: 'الجمع بين النيترات وأدوية الضعف الجنسي يسبب هبوطاً حاداً في الضغط قد يهدد الحياة.' },
  { a: { kind: 'class', value: 'opioid' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'critical', note: 'المسكّن الأفيوني مع المهدئ يثبّط التنفس بشدة لدى كبار السن.' },
  { a: { kind: 'class', value: 'opioid' }, b: { kind: 'class', value: 'zDrug' }, severity: 'critical', note: 'المسكّن الأفيوني مع المنوّم يثبّط التنفس ويزيد خطر السقوط.' },
  { a: { kind: 'class', value: 'tricyclic' }, b: { kind: 'class', value: 'cholinesteraseInhibitor' }, severity: 'critical', note: 'مضاد الاكتئاب ثلاثي الحلقات مضاد قوي للكولين؛ يُلغي مفعول دواء الزهايمر ويزيد التشوش.' },
  { a: { kind: 'class', value: 'potassiumSparingDiuretic' }, b: { kind: 'class', value: 'potassium' }, severity: 'critical', note: 'مدرّ موفّر للبوتاسيوم مع مكمّل بوتاسيوم: خطر ارتفاع البوتاسيوم واضطراب نظم القلب.' },
  { a: { kind: 'ingredient', value: 'clarithromycin' }, b: { kind: 'ingredient', value: 'simvastatin' }, severity: 'critical', note: 'كلاريثروميسين يرفع تركيز سيمفاستاتين بشدة ويسبب انحلال العضلات؛ يُوقف الستاتين خلال المضاد الحيوي.' },
  { a: { kind: 'ingredient', value: 'clarithromycin' }, b: { kind: 'ingredient', value: 'colchicine' }, severity: 'critical', note: 'كلاريثروميسين يرفع سمية الكولشيسين إلى مستوى خطير.' },
  { a: { kind: 'ingredient', value: 'methotrexate' }, b: { kind: 'ingredient', value: 'co-trimoxazole' }, severity: 'critical', note: 'سبترين مع ميثوتريكسات يثبّط نخاع العظم بشدة.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'anticoagulant' }, severity: 'critical', note: 'مضادا تخثر معاً يضاعفان خطر النزيف؛ لا يُجمعان إلا بخطة انتقال من الطبيب.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'ssri' }, severity: 'moderate', note: 'مضاد الاكتئاب يزيد خطر النزيف مع مضاد التخثر؛ راقب الكدمات ونزيف اللثة.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'snri' }, severity: 'moderate', note: 'مضاد الاكتئاب يزيد خطر النزيف مع مضاد التخثر؛ راقب الكدمات ونزيف اللثة.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'macrolide' }, severity: 'moderate', note: 'المضاد الحيوي يرفع تأثير مضاد التخثر؛ قد يلزم فحص السيولة خلال العلاج.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'antifungal' }, severity: 'moderate', note: 'مضاد الفطريات يرفع تأثير مضاد التخثر؛ يُفحص INR خلال العلاج.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'أميودارون يرفع تأثير الوارفارين بوضوح؛ تُخفَّض الجرعة بإشراف الطبيب.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'ingredient', value: 'metronidazole' }, severity: 'moderate', note: 'فلاجيل يرفع تأثير الوارفارين؛ يُفحص INR خلال العلاج.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'ingredient', value: 'co-trimoxazole' }, severity: 'moderate', note: 'سبترين يرفع تأثير الوارفارين بشدة؛ يُفحص INR خلال العلاج.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'ingredient', value: 'carbamazepine' }, severity: 'moderate', note: 'تغريتول يُضعف مفعول مضاد التخثر؛ تُراقَب السيولة عند البدء أو الإيقاف.' },
  { a: { kind: 'class', value: 'antiplatelet' }, b: { kind: 'class', value: 'snri' }, severity: 'moderate', note: 'يزيد خطر النزيف عند الجمع بينهما.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'nsaid' }, severity: 'moderate', note: 'مسكّنا التهاب معاً يضاعفان خطر النزيف وضرر الكلى دون فائدة إضافية.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'corticosteroid' }, severity: 'moderate', note: 'الكورتيزون مع مسكّن الالتهاب يرفع خطر قرحة المعدة ونزيفها؛ يُفضَّل حماية المعدة.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'snri' }, severity: 'moderate', note: 'يزيد خطر نزيف المعدة عند الجمع بينهما.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'potassiumSparingDiuretic' }, severity: 'moderate', note: 'مسكّن الالتهاب مع المدرّ يُجهد الكلى ويرفع البوتاسيوم.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'ingredient', value: 'methotrexate' }, severity: 'moderate', note: 'مسكّن الالتهاب يرفع تركيز الميثوتريكسات؛ يُستخدم بحذر وبإشراف الطبيب.' },
  { a: { kind: 'class', value: 'aceInhibitor' }, b: { kind: 'class', value: 'potassiumSparingDiuretic' }, severity: 'moderate', note: 'خطر ارتفاع البوتاسيوم؛ يُراقَب بالتحليل الدوري.' },
  { a: { kind: 'class', value: 'arb' }, b: { kind: 'class', value: 'potassiumSparingDiuretic' }, severity: 'moderate', note: 'خطر ارتفاع البوتاسيوم؛ يُراقَب بالتحليل الدوري.' },
  { a: { kind: 'class', value: 'aceInhibitor' }, b: { kind: 'class', value: 'potassium' }, severity: 'moderate', note: 'دواء الضغط يحبس البوتاسيوم؛ لا يُضاف مكمّل بوتاسيوم دون تحليل.' },
  { a: { kind: 'class', value: 'arb' }, b: { kind: 'class', value: 'potassium' }, severity: 'moderate', note: 'دواء الضغط يحبس البوتاسيوم؛ لا يُضاف مكمّل بوتاسيوم دون تحليل.' },
  { a: { kind: 'class', value: 'aceInhibitor' }, b: { kind: 'ingredient', value: 'co-trimoxazole' }, severity: 'moderate', note: 'سبترين مع دواء الضغط يرفع البوتاسيوم لدى كبار السن.' },
  { a: { kind: 'class', value: 'arb' }, b: { kind: 'ingredient', value: 'co-trimoxazole' }, severity: 'moderate', note: 'سبترين مع دواء الضغط يرفع البوتاسيوم لدى كبار السن.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'كلاهما يبطئ القلب؛ يُراقَب النبض والدوخة.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'cardiacGlycoside' }, severity: 'moderate', note: 'كلاهما يبطئ القلب؛ يُراقَب النبض والدوخة.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'ingredient', value: 'clonidine' }, severity: 'moderate', note: 'إيقاف الكلونيدين فجأة مع حاصر بيتا يرفع الضغط بشدة؛ لا يُوقف أيٌّ منهما دون الطبيب.' },
  { a: { kind: 'class', value: 'nonDihydropyridineCCB' }, b: { kind: 'class', value: 'cardiacGlycoside' }, severity: 'moderate', note: 'يرفع تركيز الديجوكسين ويبطئ القلب؛ يُراقَب النبض.' },
  { a: { kind: 'class', value: 'nonDihydropyridineCCB' }, b: { kind: 'ingredient', value: 'simvastatin' }, severity: 'moderate', note: 'يرفع تركيز سيمفاستاتين؛ تُحدَّد الجرعة بـ١٠ ملغ.' },
  { a: { kind: 'class', value: 'nonDihydropyridineCCB' }, b: { kind: 'ingredient', value: 'atorvastatin' }, severity: 'moderate', note: 'يرفع تركيز الستاتين؛ راقب ألم العضلات.' },
  { a: { kind: 'class', value: 'diuretic' }, b: { kind: 'class', value: 'cardiacGlycoside' }, severity: 'moderate', note: 'نقص البوتاسيوم من المدرّ يزيد سمية الديجوكسين؛ يُراقَب البوتاسيوم.' },
  { a: { kind: 'class', value: 'statin' }, b: { kind: 'class', value: 'macrolide' }, severity: 'moderate', note: 'المضاد الحيوي يرفع تركيز الستاتين؛ راقب ألم العضلات أو أوقف الستاتين مؤقتاً بإشراف الطبيب.' },
  { a: { kind: 'class', value: 'statin' }, b: { kind: 'class', value: 'antifungal' }, severity: 'moderate', note: 'مضاد الفطريات يرفع تركيز الستاتين؛ راقب ألم العضلات.' },
  { a: { kind: 'class', value: 'statin' }, b: { kind: 'class', value: 'fibrate' }, severity: 'moderate', note: 'الجمع يزيد خطر التهاب العضلات؛ يُراقَب الألم العضلي والبول الداكن.' },
  { a: { kind: 'class', value: 'statin' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'أميودارون يرفع تركيز الستاتين؛ تُحدَّد جرعة سيمفاستاتين بـ٢٠ ملغ.' },
  { a: { kind: 'class', value: 'statin' }, b: { kind: 'ingredient', value: 'colchicine' }, severity: 'moderate', note: 'الجمع يزيد خطر اعتلال العضلات.' },
  { a: { kind: 'class', value: 'sulfonylurea' }, b: { kind: 'class', value: 'antifungal' }, severity: 'moderate', note: 'مضاد الفطريات يرفع تأثير خافض السكر؛ راقب هبوط السكر.' },
  { a: { kind: 'class', value: 'sulfonylurea' }, b: { kind: 'ingredient', value: 'co-trimoxazole' }, severity: 'moderate', note: 'سبترين يزيد خطر هبوط السكر مع خافض السكر.' },
  { a: { kind: 'class', value: 'sulfonylurea' }, b: { kind: 'class', value: 'fluoroquinolone' }, severity: 'moderate', note: 'المضاد الحيوي قد يسبب اضطراب السكر صعوداً وهبوطاً؛ يُقاس السكر أكثر خلال العلاج.' },
  { a: { kind: 'class', value: 'insulin' }, b: { kind: 'class', value: 'fluoroquinolone' }, severity: 'moderate', note: 'المضاد الحيوي قد يسبب اضطراب السكر صعوداً وهبوطاً؛ يُقاس السكر أكثر خلال العلاج.' },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'corticosteroid' }, severity: 'moderate', note: 'الجمع يرفع خطر تمزق الأوتار لدى كبار السن.' },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب.' },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'mineral' }, severity: 'moderate', note: 'المعادن تمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'fluoroquinolone' }, b: { kind: 'class', value: 'antacid' }, severity: 'moderate', note: 'مضاد الحموضة يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'macrolide' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب.' },
  { a: { kind: 'class', value: 'macrolide' }, b: { kind: 'class', value: 'cardiacGlycoside' }, severity: 'moderate', note: 'المضاد الحيوي يرفع تركيز الديجوكسين؛ راقب الغثيان وبطء النبض.' },
  { a: { kind: 'class', value: 'macrolide' }, b: { kind: 'ingredient', value: 'domperidone' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ يُفضَّل بديل للغثيان خلال المضاد الحيوي.' },
  { a: { kind: 'class', value: 'macrolide' }, b: { kind: 'ingredient', value: 'carbamazepine' }, severity: 'moderate', note: 'المضاد الحيوي يرفع تركيز تغريتول إلى حد السمية.' },
  { a: { kind: 'class', value: 'antifungal' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'مضاد الفطريات يرفع تركيز المهدئ ويزيد النعاس.' },
  { a: { kind: 'class', value: 'antifungal' }, b: { kind: 'ingredient', value: 'domperidone' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ يُفضَّل بديل للغثيان.' },
  { a: { kind: 'class', value: 'antifungal' }, b: { kind: 'ingredient', value: 'carbamazepine' }, severity: 'moderate', note: 'مضاد الفطريات يرفع تركيز تغريتول.' },
  { a: { kind: 'class', value: 'tetracycline' }, b: { kind: 'class', value: 'calcium' }, severity: 'moderate', note: 'الكالسيوم يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'tetracycline' }, b: { kind: 'class', value: 'iron' }, severity: 'moderate', note: 'الحديد يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'tetracycline' }, b: { kind: 'class', value: 'mineral' }, severity: 'moderate', note: 'المعادن تمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'tetracycline' }, b: { kind: 'class', value: 'antacid' }, severity: 'moderate', note: 'مضاد الحموضة يمنع امتصاص المضاد الحيوي؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'bisphosphonate' }, b: { kind: 'class', value: 'calcium' }, severity: 'moderate', note: 'الكالسيوم يمنع امتصاص دواء العظام؛ يُؤخذ دواء العظام على الريق ويُفصل ساعتين على الأقل.', gapHours: 2 },
  { a: { kind: 'class', value: 'bisphosphonate' }, b: { kind: 'class', value: 'iron' }, severity: 'moderate', note: 'الحديد يمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.', gapHours: 2 },
  { a: { kind: 'class', value: 'bisphosphonate' }, b: { kind: 'class', value: 'mineral' }, severity: 'moderate', note: 'المعادن تمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.', gapHours: 2 },
  { a: { kind: 'class', value: 'bisphosphonate' }, b: { kind: 'class', value: 'antacid' }, severity: 'moderate', note: 'مضاد الحموضة يمنع امتصاص دواء العظام؛ يُفصل بينهما ساعتين على الأقل.', gapHours: 2 },
  { a: { kind: 'class', value: 'opioid' }, b: { kind: 'class', value: 'gabapentinoid' }, severity: 'moderate', note: 'الجمع يزيد النعاس وتثبيط التنفس؛ تُخفَّض الجرعات لدى كبار السن.' },
  { a: { kind: 'class', value: 'opioid' }, b: { kind: 'class', value: 'antipsychotic' }, severity: 'moderate', note: 'الجمع يزيد النعاس الشديد وخطر السقوط.' },
  { a: { kind: 'class', value: 'opioid' }, b: { kind: 'class', value: 'firstGenAntihistamine' }, severity: 'moderate', note: 'الجمع يزيد النعاس الشديد والإمساك والتشوش.' },
  { a: { kind: 'ingredient', value: 'tramadol' }, b: { kind: 'class', value: 'ssri' }, severity: 'moderate', note: 'ترامادول مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين والتشنجات.' },
  { a: { kind: 'ingredient', value: 'tramadol' }, b: { kind: 'class', value: 'snri' }, severity: 'moderate', note: 'ترامادول مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين والتشنجات.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'class', value: 'triptan' }, severity: 'moderate', note: 'خطر متلازمة السيروتونين؛ راقب التعرّق والرجفة وتسارع النبض.' },
  { a: { kind: 'class', value: 'snri' }, b: { kind: 'class', value: 'triptan' }, severity: 'moderate', note: 'خطر متلازمة السيروتونين؛ راقب التعرّق والرجفة وتسارع النبض.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'class', value: 'tricyclic' }, severity: 'moderate', note: 'مضادا اكتئاب معاً يرفعان خطر متلازمة السيروتونين؛ لا يُجمعان إلا بخطة من الطبيب.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'class', value: 'snri' }, severity: 'moderate', note: 'مضادا اكتئاب معاً يرفعان خطر متلازمة السيروتونين؛ لا يُجمعان إلا بخطة من الطبيب.' },
  { a: { kind: 'class', value: 'ssri' }, b: { kind: 'ingredient', value: 'dextromethorphan' }, severity: 'moderate', note: 'دواء الكحة مع مضاد الاكتئاب يرفع خطر متلازمة السيروتونين.' },
  { a: { kind: 'class', value: 'nmdaAntagonist' }, b: { kind: 'ingredient', value: 'dextromethorphan' }, severity: 'moderate', note: 'دواء الكحة يعمل بآلية الميمانتين نفسها ويزيد الدوخة والتشوش؛ يُختار شراب كحة آخر.' },
  { a: { kind: 'class', value: 'tricyclic' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'الجمع يزيد النعاس والتشوش وخطر السقوط.' },
  { a: { kind: 'class', value: 'tricyclic' }, b: { kind: 'class', value: 'firstGenAntihistamine' }, severity: 'moderate', note: 'كلاهما مضاد للكولين؛ جفاف الفم والإمساك واحتباس البول والتشوش.' },
  { a: { kind: 'class', value: 'tricyclic' }, b: { kind: 'class', value: 'anticholinergic' }, severity: 'moderate', note: 'كلاهما مضاد للكولين؛ جفاف الفم والإمساك واحتباس البول والتشوش.' },
  { a: { kind: 'class', value: 'tricyclic' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب.' },
  { a: { kind: 'class', value: 'antipsychotic' }, b: { kind: 'class', value: 'levodopa' }, severity: 'moderate', note: 'مضاد الذهان يُضعف دواء باركنسون ويزيد التيبّس؛ يُراجع طبيب الأعصاب.' },
  { a: { kind: 'class', value: 'antipsychotic' }, b: { kind: 'class', value: 'dopamineAgonist' }, severity: 'moderate', note: 'مضاد الذهان يُضعف دواء باركنسون ويزيد التيبّس؛ يُراجع طبيب الأعصاب.' },
  { a: { kind: 'class', value: 'antipsychotic' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'الجمع يزيد النعاس الشديد وخطر السقوط.' },
  { a: { kind: 'class', value: 'antipsychotic' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'كلاهما يطيل فترة QT؛ خطر اضطراب نظم القلب.' },
  { a: { kind: 'class', value: 'antipsychotic' }, b: { kind: 'ingredient', value: 'metoclopramide' }, severity: 'moderate', note: 'كلاهما يسبب حركات لا إرادية وتيبّساً؛ يُفضَّل بديل للغثيان.' },
  { a: { kind: 'class', value: 'levodopa' }, b: { kind: 'ingredient', value: 'metoclopramide' }, severity: 'moderate', note: 'بريمبران يُضعف دواء باركنسون؛ يُفضَّل دومبيريدون أو بديل آخر.' },
  { a: { kind: 'class', value: 'anticholinergic' }, b: { kind: 'class', value: 'firstGenAntihistamine' }, severity: 'moderate', note: 'كلاهما مضاد للكولين؛ يتضاعف الإمساك واحتباس البول والتشوش.' },
  { a: { kind: 'class', value: 'zDrug' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'منوّم مع مهدئ: نعاس نهاري شديد وخطر السقوط.' },
  { a: { kind: 'class', value: 'gabapentinoid' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'moderate', note: 'الجمع يزيد النعاس والدوخة وخطر السقوط.' },
  { a: { kind: 'class', value: 'cardiacGlycoside' }, b: { kind: 'class', value: 'antiarrhythmic' }, severity: 'moderate', note: 'أميودارون يرفع تركيز الديجوكسين؛ تُخفَّض جرعة الديجوكسين إلى النصف غالباً.' },
  { a: { kind: 'class', value: 'alphaBlocker' }, b: { kind: 'class', value: 'pde5Inhibitor' }, severity: 'moderate', note: 'هبوط الضغط عند الوقوف؛ يُفصل بينهما ٤ ساعات على الأقل.', gapHours: 4 },
  { a: { kind: 'class', value: 'antigout' }, b: { kind: 'class', value: 'anticoagulant' }, severity: 'moderate', note: 'ألوبيورينول يرفع تأثير الوارفارين؛ يُفحص INR عند البدء.' },
  { a: { kind: 'class', value: 'glp1Agonist' }, b: { kind: 'class', value: 'insulin' }, severity: 'moderate', note: 'الجمع يزيد خطر هبوط السكر؛ تُخفَّض جرعة الأنسولين غالباً عند البدء.' },
  { a: { kind: 'class', value: 'glp1Agonist' }, b: { kind: 'class', value: 'sulfonylurea' }, severity: 'moderate', note: 'الجمع يزيد خطر هبوط السكر؛ تُخفَّض جرعة السلفونيل يوريا غالباً.' },
  { a: { kind: 'class', value: 'sglt2Inhibitor' }, b: { kind: 'class', value: 'diuretic' }, severity: 'moderate', note: 'كلاهما يُفقد السوائل؛ خطر الجفاف وهبوط الضغط لدى كبار السن.' },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'mineral' }, severity: 'mild', note: 'المعادن تقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.', gapHours: 4 },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'antacid' }, severity: 'mild', note: 'مضاد الحموضة يقلل امتصاص هرمون الغدة؛ يُفصل بينهما ٤ ساعات.', gapHours: 4 },
  { a: { kind: 'class', value: 'thyroid' }, b: { kind: 'class', value: 'h2Blocker' }, severity: 'mild', note: 'قد يقل امتصاص هرمون الغدة؛ يُراقَب تحليل الغدة.' },
  { a: { kind: 'class', value: 'calcium' }, b: { kind: 'class', value: 'mineral' }, severity: 'mild', note: 'يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'iron' }, b: { kind: 'class', value: 'mineral' }, severity: 'mild', note: 'يتنافسان على الامتصاص؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'iron' }, b: { kind: 'class', value: 'antacid' }, severity: 'mild', note: 'مضاد الحموضة يقلل امتصاص الحديد؛ يُفصل بينهما ساعتين.', gapHours: 2 },
  { a: { kind: 'class', value: 'iron' }, b: { kind: 'class', value: 'protonPumpInhibitor' }, severity: 'mild', note: 'قلة حموضة المعدة تقلل امتصاص الحديد؛ يُراقَب تحليل الدم.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'omega3' }, severity: 'mild', note: 'زيت السمك يزيد النزيف قليلاً مع مضاد التخثر؛ راقب الكدمات.' },
  { a: { kind: 'class', value: 'anticoagulant' }, b: { kind: 'class', value: 'corticosteroid' }, severity: 'mild', note: 'الكورتيزون قد يرفع خطر نزيف المعدة مع مضاد التخثر.' },
  { a: { kind: 'class', value: 'antiplatelet' }, b: { kind: 'class', value: 'corticosteroid' }, severity: 'mild', note: 'الكورتيزون يزيد تهيج المعدة مع مضاد الصفائح؛ يُؤخذان مع الأكل.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'bronchodilator' }, severity: 'mild', note: 'حاصر بيتا قد يُضعف مفعول بخاخ الربو؛ يُفضَّل حاصر بيتا انتقائي.' },
  { a: { kind: 'class', value: 'betaBlocker' }, b: { kind: 'class', value: 'decongestant' }, severity: 'mild', note: 'مزيل الاحتقان يرفع الضغط ويعاكس دواء الضغط.' },
  { a: { kind: 'class', value: 'dihydropyridineCCB' }, b: { kind: 'ingredient', value: 'simvastatin' }, severity: 'mild', note: 'أملوديبين يرفع تركيز سيمفاستاتين؛ تُحدَّد الجرعة بـ٢٠ ملغ.' },
  { a: { kind: 'class', value: 'dihydropyridineCCB' }, b: { kind: 'class', value: 'alphaBlocker' }, severity: 'mild', note: 'دوخة عند الوقوف في بداية العلاج؛ انهض ببطء.' },
  { a: { kind: 'class', value: 'diuretic' }, b: { kind: 'class', value: 'corticosteroid' }, severity: 'mild', note: 'كلاهما يخفض البوتاسيوم؛ يُراقَب بالتحليل.' },
  { a: { kind: 'class', value: 'corticosteroid' }, b: { kind: 'class', value: 'sulfonylurea' }, severity: 'mild', note: 'الكورتيزون يرفع السكر ويُضعف خافض السكر؛ يُقاس السكر أكثر.' },
  { a: { kind: 'class', value: 'corticosteroid' }, b: { kind: 'class', value: 'insulin' }, severity: 'mild', note: 'الكورتيزون يرفع السكر؛ قد تحتاج جرعة الأنسولين تعديلاً.' },
  { a: { kind: 'class', value: 'corticosteroid' }, b: { kind: 'class', value: 'biguanide' }, severity: 'mild', note: 'الكورتيزون يرفع السكر؛ يُقاس السكر أكثر خلال العلاج.' },
  { a: { kind: 'class', value: 'dpp4Inhibitor' }, b: { kind: 'class', value: 'sulfonylurea' }, severity: 'mild', note: 'الجمع يزيد خطر هبوط السكر قليلاً؛ لا تفوّت الوجبات.' },
  { a: { kind: 'class', value: 'sglt2Inhibitor' }, b: { kind: 'class', value: 'insulin' }, severity: 'mild', note: 'الجمع قد يزيد هبوط السكر؛ يُراقَب.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'sglt2Inhibitor' }, severity: 'mild', note: 'كلاهما يُجهد الكلى عند الجفاف؛ اشرب ماءً كافياً.' },
  { a: { kind: 'class', value: 'nsaid' }, b: { kind: 'class', value: 'bisphosphonate' }, severity: 'mild', note: 'كلاهما يهيّج المريء والمعدة؛ راقب حرقة الصدر.' },
  { a: { kind: 'class', value: 'cardiacGlycoside' }, b: { kind: 'class', value: 'potassiumSparingDiuretic' }, severity: 'mild', note: 'سبيرونولاكتون يرفع تركيز الديجوكسين قليلاً؛ يُراقَب.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'antipsychotic' }, severity: 'mild', note: 'قد يزيد الحركات اللاإرادية؛ يُراقَب.' },
  { a: { kind: 'class', value: 'cholinesteraseInhibitor' }, b: { kind: 'class', value: 'nsaid' }, severity: 'mild', note: 'كلاهما يهيّج المعدة؛ يُؤخذ المسكّن مع الأكل.' },
  { a: { kind: 'class', value: 'anticonvulsant' }, b: { kind: 'class', value: 'benzodiazepine' }, severity: 'mild', note: 'الجمع يزيد النعاس والدوخة.' },
  { a: { kind: 'ingredient', value: 'methotrexate' }, b: { kind: 'class', value: 'penicillin' }, severity: 'mild', note: 'البنسلين يبطئ التخلص من الميثوتريكسات؛ يُراقَب.' },
  { a: { kind: 'class', value: 'laxative' }, b: { kind: 'class', value: 'diuretic' }, severity: 'mild', note: 'الإفراط في الملين مع المدرّ يخفض البوتاسيوم؛ لا تزد الجرعة دون الطبيب.' },];

// MARK: - البطاقات

const entry = (
  ingredient: string,
  latinIngredient: string,
  brands: string[],
  drugClass: DrugClass,
  timing: PreferredTiming,
  defaultInstruction: IntakeInstruction,
  tip: string,
  caregiverNote: string
): DrugEntry => ({ ingredient, latinIngredient, brands, drugClass, timing, defaultInstruction, patientTip: tip, caregiverNote });

export const entries: DrugEntry[] = [
  entry('بيسوبرولول', 'bisoprolol', ['كونكور', 'concor', 'bisoprolol', 'بيسوبرولول', 'كاردكس', 'cardex', 'بيسوتاب', 'bisotab', 'سيليكتا', 'اوبسول', 'BISCOR', 'بيستونال', 'كارديوبرول', 'بيتاكور', 'كونكور كور', 'بيسولول', 'كارديكور بلس'], 'betaBlocker', 'morning', 'none', 'خذها صباحاً مع كوب ماء، في الوقت نفسه كل يوم.', 'حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض.'),
  entry('باراسيتامول', 'paracetamol', ['بنادول', 'panadol', 'فيفادول', 'fevadol', 'ادول', 'adol', 'باراسيتامول', 'paracetamol', 'تايلينول', 'tylenol', 'فيفادول فاست', 'fevadol fast', 'فيفادول اس اف', 'fevadol sf', 'فيفادول إكسترا', 'fevadol extra', 'رياجسك', 'بانادول ادفانس', 'سيتال', 'بانادول', 'بانادول للأطفال والرضع', 'باراسيتامول فاركو بى', 'بيديامول', 'تايلينول فورت', 'إميدول', 'بانادريكس', 'فيفادول إس.إف', 'أومول', 'ديفادول', 'باندا أدفانس', 'باندا', 'بانادريكس للأطفال والرضع', 'بانادول ذائب', 'بانادول اكستند'], 'analgesic', 'anyTime', 'none', 'مع كوب ماء كامل، واترك ٦ ساعات بين الجرعات.', 'الحد الأقصى ٣ غرام يومياً لكبار السن.'),
  entry('إيبوبروفين', 'ibuprofen', ['بروفين', 'brufen', 'ادفيل', 'advil', 'ايبوبروفين', 'ibuprofen', 'نوروفين', 'nurofen', 'سابوفين', 'sapofen', 'سابوفين الصغير', 'sapofen junior', 'إميفين', 'میدافین', 'جازوفين', 'مافو', 'نيوروفين للأطفال', 'نيوروفين', 'اومافن', 'PROFINAL', 'PROFINAL Pediatric', 'SPEDIFEN', 'فلاموتال'], 'nsaid', 'withMeals', 'withFood', 'بعد الأكل مباشرة حتى لا تؤلمك معدتك.', 'يُتجنب مع أمراض الكلى والقلب ومضادات التخثر.'),
  entry('أسبرين', 'aspirin', ['اسبرين', 'aspirin', 'جوسبرين', 'jusprin', 'اسبوكيد', 'aspocid', 'أسبيكارد', 'aspicard', 'اسبيرين الكبار', 'دسبرين', 'أزيرا', 'اسبرين للحماية'], 'antiplatelet', 'evening', 'withFood', 'بعد العشاء مع كوب ماء.', 'مضاد صفائح بجرعة وقائية؛ يُراقَب النزيف.'),
  entry('كلوبيدوغريل', 'clopidogrel', ['بلافيكس', 'plavix', 'كلوبيدوغريل', 'clopidogrel', 'باليتا', 'paleta', 'بيدوفيكس', 'pedovex', 'بيدوز', 'كلوقريل', 'ديفاسك', 'رافيكسا', 'ونكلابز', 'كلوباسين', 'كيوبيدو'], 'antiplatelet', 'morning', 'none', 'في الوقت نفسه كل صباح مع كوب ماء.', 'يُضعفه الأوميبرازول؛ لا يُوقف قبل أي عملية دون الطبيب.'),
  entry('وارفارين', 'warfarin', ['وارفارين', 'warfarin', 'كومادين', 'coumadin', 'مارفان', 'marevan', 'وارفرين كو', 'سولفارين', 'كوفاتكس', 'Coufatex', 'وارفارين مكلویدس'], 'anticoagulant', 'evening', 'none', 'في الوقت نفسه كل مساء، ولا تغيّر كمية الخضار الورقية فجأة.', 'يتطلب فحص INR دورياً؛ تداخلات كثيرة.'),
  entry('أتورفاستاتين', 'atorvastatin', ['ليبيتور', 'lipitor', 'اتورفاستاتين', 'atorvastatin', 'اتور', 'ator', 'توفاست', 'tovast', 'أتورتاب', 'atortab', 'لورفاست', 'lorvast', 'تيوليب', 'أتورفا', 'ستورفاس', 'أزتوليب', 'أستاتن', 'ليبيكيور', 'اتورليب', 'تورفاكول', 'لد نور'], 'statin', 'evening', 'none', 'بعد العشاء أو قبل النوم مع كوب ماء.', 'يُراقَب ألم العضلات ووظائف الكبد.'),
  entry('سيمفاستاتين', 'simvastatin', ['زوكور', 'zocor', 'سيمفاستاتين', 'simvastatin', 'فاستا', 'vasta', 'فيسكور', 'سمفاجن', 'سيمفا', 'SIMCOR'], 'statin', 'bedtime', 'beforeSleep', 'قبل النوم مباشرة مع كوب ماء.', 'أفضل مفعول ليلاً؛ يُتجنب عصير الجريب فروت.'),
  entry('روسوفاستاتين', 'rosuvastatin', ['كريستور', 'crestor', 'روسوفاستاتين', 'rosuvastatin', 'كريفاست', 'crevast', 'كريسوتاب', 'cresotab', 'إيفارين', 'ivarin', 'فروسيتور', 'frositor', 'روسوتاب', 'rosutab', 'روسوفاس', 'زيروسا', 'روكسارديو', 'كوليتاردا', 'ريسوڤا', 'كريسكول', 'فيرونتا', 'روكسيتور', 'روقلب', 'روفاستا', 'إميروس', 'Rosalus', 'Serova', 'روفاستين', 'روزافي', 'دوكروزا', 'روسجان', 'سوفا', 'روزا', 'Rastor', 'SCOLTA', 'روست', 'روسفاكور', 'روسفلكور', 'فیرتكس', 'روزفيرا', 'روسويرا', 'Rozitta'], 'statin', 'evening', 'none', 'في المساء مع كوب ماء.', 'يُراقَب ألم العضلات.'),
  entry('ميتفورمين', 'metformin', ['جلوكوفاج', 'glucophage', 'ميتفورمين', 'metformin', 'سيدوفاج', 'cidophage', 'فورميت', 'formit', 'فورميت إكس أر', 'formit xr', 'ميتفور', 'metfor', 'ديافاج', 'فورميت أر', 'ديافور اكس ار', 'ديافوراكس ار', 'Lodiab', 'اومفورمين', 'ميتفورمين هيكسال', 'DIALON'], 'biguanide', 'withMeals', 'withFood', 'مع الأكل حتى لا تؤلمك معدتك.', 'يُوقف مؤقتاً قبل الصبغة الإشعاعية؛ يُراقَب فيتامين ب١٢.'),
  entry('غليكلازيد', 'gliclazide', ['ديامكرون', 'diamicron', 'غليكلازيد', 'جليكلازيد', 'gliclazide', 'جليز', 'glaze', 'اكس نوفیكرون', 'زيغليك ام ار', 'كلاز معدلة التحرر', 'غلایفنزا', 'ديامايكرون ام أر', 'ديامايكرون'], 'sulfonylurea', 'morning', 'beforeFood', 'قبل الإفطار، ولا تتركها دون أكل بعدها.', 'خطر هبوط السكر إن فاتت الوجبة.'),
  entry('غليبنكلاميد', 'glibenclamide', ['داونيل', 'daonil', 'غليبنكلاميد', 'glibenclamide'], 'sulfonylurea', 'morning', 'beforeFood', 'قبل الإفطار، ولا تتركها دون أكل بعدها.', 'غير مفضَّل لكبار السن لخطر هبوط السكر الطويل.'),
  entry('أنسولين', 'insulin', ['انسولين', 'insulin', 'لانتوس', 'lantus', 'نوفورابيد', 'novorapid', 'ميكستارد', 'mixtard', 'تريسيبا', 'tresiba', 'لانتوس سولوستار', 'مكستارد', 'اكترابيد'], 'insulin', 'withMeals', 'beforeFood', 'قبل الأكل بربع ساعة، وتأكد أن الوجبة جاهزة.', 'دواء حرج؛ يُراقَب السكر قبل كل جرعة.'),
  entry('أوميبرازول', 'omeprazole', ['لوسيك', 'losec', 'اوميبرازول', 'omeprazole', 'ريسك', 'risek', 'اوميز', 'omez', 'إيموباك', 'emopack', 'omiz', 'دودوميز', 'dudomez', 'إميلوك', 'أوميرال', 'OMEPREX', 'أسيلوك', 'HYPOSEC', 'نواكسو', 'اوبرازول', 'لوسيك موبس', 'إبيرازول', 'جاسيك'], 'protonPumpInhibitor', 'morning', 'emptyStomach', 'قبل الإفطار بنصف ساعة على معدة فارغة.', 'الاستخدام الطويل يقلل المغنيسيوم وب١٢.'),
  entry('إيزوميبرازول', 'esomeprazole', ['نيكسيوم', 'nexium', 'ايزوميبرازول', 'esomeprazole', 'إيزورا', 'ezora', 'نكسول', 'nexol', 'سيزمو', 'إيزوكسو', 'إیمانیرا', 'فينترا', 'إيزوميب', 'نكسيوم', 'ريستوماب', 'ESOPOLE', 'إيزيوم'], 'protonPumpInhibitor', 'morning', 'emptyStomach', 'قبل الإفطار بنصف ساعة على معدة فارغة.', 'الاستخدام الطويل يقلل المغنيسيوم وب١٢.'),
  entry('بانتوبرازول', 'pantoprazole', ['بانتوزول', 'pantozol', 'بانتوبرازول', 'pantoprazole', 'كونترولوك', 'controloc', 'بروتون', 'proton', 'جاستروبان', 'gastropan', 'توبرازول', 'toprazol', 'toprazole', 'بانريست', 'بانتولوك', 'بانتوفير', 'بانتوماكس', 'ريابنتا', 'بانتوبرازول دواء هيلث', 'RAZON', 'بانتروكس', 'بانتول', 'Nolpaza'], 'protonPumpInhibitor', 'morning', 'emptyStomach', 'قبل الإفطار بنصف ساعة على معدة فارغة.', 'البديل الأأمن مع كلوبيدوغريل.'),
  entry('دونيبيزيل', 'donepezil', ['اريسبت', 'aricept', 'دونيبيزيل', 'donepezil', 'ديمنتيل', 'dementil', 'ألزيل', 'ألزمید', 'دمنتيل', 'بوليزا'], 'cholinesteraseInhibitor', 'bedtime', 'beforeSleep', 'قبل النوم مباشرة مع كوب ماء.', 'يُراقَب النبض البطيء والغثيان أول أسبوعين؛ إن سبب أحلاماً مزعجة يُنقل إلى الصباح.'),
  entry('ريفاستيغمين', 'rivastigmine', ['اكسيلون', 'exelon', 'ريفاستيغمين', 'rivastigmine', 'إكسلون', 'ريفيتال'], 'cholinesteraseInhibitor', 'withMeals', 'withFood', 'مع الإفطار ومع العشاء.', 'اللصقة تُبدَّل يومياً في مكان مختلف؛ الغثيان شائع مع الأقراص.'),
  entry('ميمانتين', 'memantine', ['ابيكسا', 'ebixa', 'ميمانتين', 'memantine', 'زيمينتا', 'zementa', 'تابيكسا', 'tabixa', 'ديمنت', 'ESPADA', 'ميماكسيا', 'ديماكسس', 'ميمنتا', 'مارلون', 'Marixino'], 'nmdaAntagonist', 'anyTime', 'none', 'في الوقت نفسه كل يوم مع كوب ماء.', 'يُعدَّل مع ضعف الكلى؛ آمن مع دونيبيزيل.'),
  entry('ليفوثيروكسين', 'levothyroxine', ['يوثيروكس', 'euthyrox', 'التروكسين', 'eltroxin', 'ليفوثيروكسين', 'levothyroxine', 'ثيروكسين', 'thyroxine', 'ليفوجاند', 'إثيروكس'], 'thyroid', 'morning', 'emptyStomach', 'على الريق أول ما تصحو، وانتظر نصف ساعة قبل الإفطار.', 'يُفصل ٤ ساعات عن الكالسيوم والحديد.'),
  entry('كالسيوم', 'calcium', ['كالسيوم', 'calcium', 'كالترات', 'caltrate', 'اوستيوكير', 'osteocare', 'كالدي', 'cal-d', 'كاربوسيت', 'كالسينيت'], 'calcium', 'withMeals', 'withFood', 'مع الأكل، ويُفضَّل مع الغداء.', 'يُفصل عن هرمون الغدة والحديد والمضادات الحيوية.'),
  entry('حديد', 'iron', ['حديد', 'iron', 'فيروجلوبين', 'feroglobin', 'فيروز', 'ferrous', 'هيموتون', 'haemoton', 'فيروز ف', 'ferose', 'ferose-f', 'فروساك', 'ferosac', 'جيكتيرون', 'jectiron', 'بلوجين', 'blogen', 'فيراديف', 'feradef', 'HEMAMAX', 'HEMAMAX F', 'Feromenta', 'HEMADID', 'فروز', 'فيرو فول', 'بيانكا', 'Feromenta Folic', 'فيرومن', 'فروز ف', 'فوليكرون', 'أيروكيد', 'فيروز فومارات'], 'iron', 'morning', 'emptyStomach', 'مع كوب عصير برتقال، بعيداً عن الشاي والحليب.', 'يسوّد البراز؛ قد يسبب إمساكاً.'),
  entry('فيتامين د', 'vitamin d', ['فيتامين د', 'vitamin d', 'd3', 'د3', 'كوليكالسيفيرول', 'cholecalciferol', 'TOPFEROL', 'سولا دي', 'ريستوريكا د', 'ديترمين', 'DIVAD', 'تيرادي', 'بلوم د', 'دي كيورا', 'فيجي فيتامين د', 'اسينشيال د', 'الڤيدال', 'ديبازا', 'توپفيرول'], 'vitaminD', 'withMeals', 'withFood', 'مع وجبة فيها دهون حتى يُمتص جيداً.', 'يُراقَب مستوى الدم كل ٦ أشهر.'),
  entry('أوميغا ٣', 'omega 3', ['اوميغا', 'omega', 'زيت السمك', 'fish oil', 'اومابيور', 'أجیمو', 'أوميجانا'], 'omega3', 'withMeals', 'withFood', 'مع الأكل حتى لا يسبب طعماً مزعجاً.', 'قد يزيد النزيف قليلاً مع مضادات التخثر.'),
  entry('أملوديبين', 'amlodipine', ['نورفاسك', 'norvasc', 'املوديبين', 'amlodipine', 'املور', 'amlor', 'أملوبين', 'amlopine', 'لوتنس', 'lotense', 'فاسكودبين', 'لوفرال', 'أمفاسك', 'لوديبام', 'أميب', 'أملوكارد', 'HYPODIPINE', 'AMLOPRESS', 'أمولار', 'املوديبين كو', 'لوفاسك', 'أموديب', 'أملوزول', 'AMLOPHAR'], 'dihydropyridineCCB', 'evening', 'none', 'في المساء مع كوب ماء، في الوقت نفسه كل يوم.', 'تورّم الكاحل شائع؛ يُراقَب الضغط.'),
  entry('فيراباميل', 'verapamil', ['ايزوبتين', 'isoptin', 'فيراباميل', 'verapamil'], 'nonDihydropyridineCCB', 'morning', 'withFood', 'مع الإفطار.', 'يبطئ القلب؛ لا يُجمع مع حاصرات بيتا.'),
  entry('ديلتيازيم', 'diltiazem', ['ديلتيازيم', 'diltiazem', 'تيلديم', 'tildiem', 'ديلزم ريتارد'], 'nonDihydropyridineCCB', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يبطئ القلب؛ لا يُجمع مع حاصرات بيتا.'),
  entry('ليسينوبريل', 'lisinopril', ['زيستريل', 'zestril', 'ليسينوبريل', 'lisinopril', 'زينوبريل', 'أوميس', 'زستريل', 'ليزينو', 'LINOPRIL'], 'aceInhibitor', 'morning', 'none', 'صباحاً مع كوب ماء.', 'السعال الجاف أثر شائع؛ يُراقَب البوتاسيوم.'),
  entry('بيريندوبريل', 'perindopril', ['كوفرسيل', 'coversyl', 'بيريندوبريل', 'perindopril', 'بروفيندا', 'provinda', 'تينوريل', 'tenoril', 'سينوريل', 'برستوبريكس'], 'aceInhibitor', 'morning', 'beforeFood', 'قبل الإفطار مع كوب ماء.', 'يُؤخذ قبل الأكل لامتصاص أفضل.'),
  entry('راميبريل', 'ramipril', ['تريتاس', 'tritace', 'راميبريل', 'ramipril', 'راميبريل ساندوز', 'أنجيرام'], 'aceInhibitor', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('فالسارتان', 'valsartan', ['ديوفان', 'diovan', 'فالسارتان', 'valsartan', 'اكسفورج', 'exforge', 'فاليستا', 'valista', 'تابوفان', 'tabuvan', 'أربافال', 'أربتين', 'سينفافال', 'أنجینیت', 'فابريس', 'DIOSTAR', 'Avysk'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('لوسارتان', 'losartan', ['كوزار', 'cozaar', 'لوسارتان', 'losartan', 'سورتيفا', 'sortiva', 'سورتيفا فورت', 'sortiva forte', 'سترافيس', 'سارتان', 'أوسارت', 'لاسين', 'أزار'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('كانديسارتان', 'candesartan', ['اتاكاند', 'atacand', 'كانديسارتان', 'candesartan', 'كانديزا', 'candeza', 'بلوبرس', 'CANDAN', 'ديسيران', 'جارديا', 'كاندان'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('فوروسيميد', 'furosemide', ['لازكس', 'lasix', 'فوروسيميد', 'furosemide', 'لازيكس', 'FUSIX', 'SALURIN', 'درولينا', 'دايوسيمايد'], 'diuretic', 'morning', 'none', 'صباحاً حتى لا يقطع نومك للحمام.', 'يُراقَب البوتاسيوم والجفاف والدوخة عند الوقوف.'),
  entry('هيدروكلوروثيازيد', 'hydrochlorothiazide', ['هيدروكلوروثيازيد', 'hydrochlorothiazide', 'hct', 'موديوريتيك', 'moduretic', 'مونوزايد', 'إزيدركس', 'MONOZIDE'], 'diuretic', 'morning', 'none', 'صباحاً حتى لا يقطع نومك للحمام.', 'يُراقَب الصوديوم والبوتاسيوم.'),
  entry('سيرترالين', 'sertraline', ['زولوفت', 'zoloft', 'سيرترالين', 'sertraline', 'لوسترال', 'lustral', 'رياسيرتال', 'سيترال', 'سولوتك', 'سرتيديب', 'لوستالين'], 'ssri', 'morning', 'withFood', 'مع الإفطار.', 'يحتاج ٤ أسابيع للمفعول؛ يُراقَب الصوديوم لدى كبار السن.'),
  entry('إسيتالوبرام', 'escitalopram', ['سيبرالكس', 'cipralex', 'اسيتالوبرام', 'escitalopram', 'إنتابرو', 'entapro', 'ديبراليكس', 'depralex', 'تابوبرام', 'tabupram', 'سيتابرو', 'إينمينت', 'DAMESTA', 'إسيتالوبرام كو', 'Exopex', 'سبراليكس', 'إسیتالاكس', 'زيلاكس', 'ديبرالكس', 'إسيتام', 'سيتوكسال', 'إنمينت', 'اكسوبكس', 'إيسيبرا'], 'ssri', 'morning', 'none', 'صباحاً مع كوب ماء.', 'الحد الأقصى ١٠ ملغ بعد الـ٦٥.'),
  entry('لورازيبام', 'lorazepam', ['اتيفان', 'ativan', 'لورازيبام', 'lorazepam'], 'benzodiazepine', 'bedtime', 'beforeSleep', 'قبل النوم فقط، ولا تقم من السرير بسرعة بعدها.', 'خطر السقوط والتشوش لدى كبار السن؛ أقصر مدة ممكنة.'),
  entry('ألبرازولام', 'alprazolam', ['زاناكس', 'xanax', 'البرازولام', 'alprazolam'], 'benzodiazepine', 'bedtime', 'beforeSleep', 'قبل النوم فقط.', 'خطر السقوط والتشوش لدى كبار السن؛ أقصر مدة ممكنة.'),
  entry('ديازيبام', 'diazepam', ['فاليوم', 'valium', 'ديازيبام', 'diazepam'], 'benzodiazepine', 'bedtime', 'beforeSleep', 'قبل النوم فقط.', 'طويل المفعول؛ غير مناسب لكبار السن.'),
  entry('كلورفينيرامين', 'chlorpheniramine', ['بولارامين', 'polaramine', 'كلورفينيرامين', 'chlorpheniramine', 'اليرجيكس', 'allergex', 'هستوب', 'histop', 'هيستوب', 'CHLOROHISTOL', 'أليرفين', 'هستان', 'Zistan', 'زيستان'], 'firstGenAntihistamine', 'bedtime', 'none', 'يسبب النعاس؛ الأفضل مساءً.', 'مضاد هيستامين قديم بتأثير مضاد للكولين؛ يُفضَّل لوراتادين.'),
  entry('ديفينهيدرامين', 'diphenhydramine', ['بيناديل', 'benadryl', 'ديفينهيدرامين', 'diphenhydramine', 'إكسيلين', 'exylin', 'إيزيبكت'], 'firstGenAntihistamine', 'bedtime', 'none', 'يسبب النعاس؛ الأفضل مساءً.', 'يُتجنب لدى مرضى الزهايمر.'),
  entry('أوكسيبوتينين', 'oxybutynin', ['ديتروبان', 'ditropan', 'اوكسيبوتينين', 'oxybutynin', 'يوريبان', 'uripan', 'سايفريد'], 'anticholinergic', 'anyTime', 'none', 'مع كوب ماء، وأخبر طبيبك إن زاد جفاف الفم.', 'مضاد كولين قوي؛ يُضعف أدوية الزهايمر ويزيد التشوش.'),
  entry('تولتيرودين', 'tolterodine', ['ديترول', 'detrol', 'تولتيرودين', 'tolterodine', 'ديتروسيتول', 'detrusitol', 'يوريديستول', 'ديتروسيتول ريتارد'], 'anticholinergic', 'anyTime', 'none', 'مع كوب ماء.', 'مضاد كولين؛ يُضعف أدوية الزهايمر.'),
  entry('سيبروفلوكساسين', 'ciprofloxacin', ['سيبرو', 'cipro', 'سيبروفلوكساسين', 'ciprofloxacin', 'سيبروباي', 'ciprobay', 'سيبروماكس', 'cipromax', 'كينوكس', 'quinox', 'سیبروجم', 'بكتول', 'سيبروكسين', 'إميسبرو', 'سيبرودار', 'اوماسيب', 'SARF', 'سيبروميد', 'سيفلوكس', 'كیوركس إل', 'سيبروجن', 'CIPROFLACIN', 'سيبروسين', 'CIPROHEXAL', 'سیبروكوین', 'CIPROPHARM'], 'fluoroquinolone', 'withMeals', 'none', 'مع كوب ماء كبير، وبعيداً عن الحليب والكالسيوم بساعتين.', 'خطر التهاب الأوتار لدى كبار السن؛ يُفصل عن المعادن.'),
  entry('ليفودوبا', 'levodopa', ['سينيميت', 'sinemet', 'ليفودوبا', 'levodopa', 'مادوبار', 'madopar', 'كاربيدوبا وليفودوبا كو', 'دوبافليكس', 'كاربيدوبا وليفودوبا سايجن', 'زيدوليف', 'ستاليفو'], 'levodopa', 'withMeals', 'beforeFood', 'قبل الأكل بنصف ساعة، وبعيداً عن اللحوم الكثيرة.', 'البروتين والحديد يقللان الامتصاص.'),
  entry('أتينولول', 'atenolol', ['تينورمين', 'tenormin', 'اتينولول', 'atenolol', 'نورموتن', 'بيتاتن', 'TENSOTIN'], 'betaBlocker', 'morning', 'none', 'صباحاً مع كوب ماء، في الوقت نفسه كل يوم.', 'حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض.'),
  entry('ميتوبرولول', 'metoprolol', ['بيتالوك', 'betaloc', 'لوبريسور', 'lopressor', 'ميتوبرولول', 'metoprolol', 'CARELIO', 'ماترودا', 'ميتولينا'], 'betaBlocker', 'morning', 'withFood', 'مع الإفطار، في الوقت نفسه كل يوم.', 'حاصر بيتا؛ لا يُوقف فجأة. يُراقَب النبض.'),
  entry('كارفيديلول', 'carvedilol', ['ديلاتريند', 'dilatrend', 'كارفيد', 'carvid', 'كارفيديلول', 'carvedilol', 'كارفيدول', 'carvidol', 'رافيلدو', 'رياكافيلول'], 'betaBlocker', 'withMeals', 'withFood', 'مع الأكل حتى لا يسبب دوخة.', 'يُؤخذ مع الطعام لتقليل هبوط الضغط عند الوقوف.'),
  entry('بروبرانولول', 'propranolol', ['اندرال', 'inderal', 'بروبرانولول', 'propranolol', 'بروتنس', 'بروبرال', 'إنديكاردين', 'إنديرال'], 'betaBlocker', 'anyTime', 'none', 'في الأوقات نفسها كل يوم مع كوب ماء.', 'غير انتقائي؛ يُتجنب مع الربو. لا يُوقف فجأة.'),
  entry('نيبيفولول', 'nebivolol', ['نيبيليت', 'nebilet', 'نيبيفولول', 'nebivolol', 'بيفوكارد', 'bivocard', 'نيباسكو', 'nebasco', 'بيفونب', 'نوفيبون', 'Mavilor'], 'betaBlocker', 'morning', 'none', 'صباحاً مع كوب ماء.', 'حاصر بيتا؛ يُراقَب النبض.'),
  entry('نيفيديبين', 'nifedipine', ['ادالات', 'adalat', 'نيفيديبين', 'nifedipine', 'ايبيلات', 'epilat', 'أدالات ال ايه', 'إبيلات'], 'dihydropyridineCCB', 'morning', 'none', 'صباحاً مع كوب ماء، ولا تمضغ القرص الممتد.', 'يُتجنب عصير الجريب فروت؛ تورّم الكاحل شائع.'),
  entry('فيلوديبين', 'felodipine', ['بلينديل', 'plendil', 'فيلوديبين', 'felodipine'], 'dihydropyridineCCB', 'morning', 'emptyStomach', 'صباحاً على الريق أو مع وجبة خفيفة.', 'يُتجنب عصير الجريب فروت.'),
  entry('ليركانيديبين', 'lercanidipine', ['زانيديب', 'zanidip', 'ليركانيديبين', 'lercanidipine', 'لرتيف'], 'dihydropyridineCCB', 'morning', 'beforeFood', 'قبل الإفطار بربع ساعة.', 'يُؤخذ قبل الأكل؛ الدهون ترفع امتصاصه.'),
  entry('كابتوبريل', 'captopril', ['كابوتين', 'capoten', 'كابتوبريل', 'captopril', 'كابريل', 'capril', 'أسيتاب', 'كابوكارد', 'نويادا'], 'aceInhibitor', 'withMeals', 'beforeFood', 'قبل الأكل بساعة مع كوب ماء.', 'قصير المفعول؛ السعال الجاف أثر شائع.'),
  entry('إنالابريل', 'enalapril', ['رينيتك', 'renitec', 'فازوتك', 'vasotec', 'انالابريل', 'enalapril', 'إنابريل', 'enapril', 'لابريل', 'كورانديل'], 'aceInhibitor', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('تيلميسارتان', 'telmisartan', ['ميكارديس', 'micardis', 'تيلميسارتان', 'telmisartan', 'نيزورتان', 'nizortan', 'تيلفوكاس', 'أوزيفلور'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('أولميسارتان', 'olmesartan', ['اولميتك', 'olmetec', 'بينيكار', 'benicar', 'اولميسارتان', 'olmesartan', 'نورماتيك', 'normatec', 'أولمي', 'اوليميستيرا', 'نورماتك', 'أولسار', 'سارولم', 'أولميترول', 'أولكونترو', 'أولميبرس'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى؛ إسهال مزمن نادر.'),
  entry('إربيسارتان', 'irbesartan', ['ابروفيل', 'aprovel', 'اربيسارتان', 'irbesartan', 'إربيتل', 'irbetel', 'إيروفيل', 'irovel', 'إيربيجين', 'إروڤل', 'زانسور', 'ارسوتان', 'أرينا', 'رايبكس', 'بيريسار', 'فيفيزاك', 'جزلان'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُراقَب البوتاسيوم ووظائف الكلى.'),
  entry('ساكوبيتريل/فالسارتان', 'sacubitril-valsartan', ['انتريستو', 'entresto', 'ساكوبيتريل', 'sacubitril', 'سافنتي', 'ساكسار', 'آرنيسين', 'إنتوڤال', 'دوفالسا', 'ساكفالي', 'أوسينتيڤ'], 'arb', 'withMeals', 'none', 'مرتين يومياً، صباحاً ومساءً.', 'لا يُجمع مع مثبطات الإنزيم المحوّل؛ فاصل ٣٦ ساعة عند التبديل.'),
  entry('إنداباميد', 'indapamide', ['ناتريلكس', 'natrilix', 'انداباميد', 'indapamide', 'ناتريليكس اس ار', 'نورمالكس'], 'diuretic', 'morning', 'none', 'صباحاً حتى لا يقطع نومك للحمام.', 'يُراقَب الصوديوم والبوتاسيوم.'),
  entry('تورسيميد', 'torsemide', ['تورسيميد', 'torsemide', 'torasemide', 'ديوفر', 'diuver', 'إكسيتورا', 'exetora', 'EXAMIDE'], 'diuretic', 'morning', 'none', 'صباحاً حتى لا يقطع نومك للحمام.', 'مدرّ قوي؛ يُراقَب الوزن والجفاف.'),
  entry('سبيرونولاكتون', 'spironolactone', ['الداكتون', 'aldactone', 'سبيرونولاكتون', 'spironolactone', 'سبيرونولاكتون أماروكس', 'سبيرونولاكتون كو', 'NORACTONE', 'نوراكتون'], 'potassiumSparingDiuretic', 'morning', 'withFood', 'مع الإفطار.', 'يرفع البوتاسيوم؛ يُراقَب بالتحليل خاصة مع أدوية الضغط.'),
  entry('أميلورايد', 'amiloride', ['اميلورايد', 'amiloride', 'ميدامور', 'midamor', 'أميوريتك'], 'potassiumSparingDiuretic', 'morning', 'withFood', 'مع الإفطار.', 'يرفع البوتاسيوم؛ يُراقَب بالتحليل.'),
  entry('كلونيدين', 'clonidine', ['كاتابريس', 'catapres', 'كلونيدين', 'clonidine'], 'otherAntihypertensive', 'anyTime', 'none', 'في الأوقات نفسها كل يوم، ولا تتوقف فجأة.', 'الإيقاف المفاجئ يرفع الضغط بشدة؛ يسبب النعاس وجفاف الفم.'),
  entry('ميثيل دوبا', 'methyldopa', ['الدوميت', 'aldomet', 'ميثيل دوبا', 'methyldopa'], 'otherAntihypertensive', 'anyTime', 'none', 'في الأوقات نفسها كل يوم.', 'يسبب النعاس؛ يُراقَب الكبد.'),
  entry('هيدرالازين', 'hydralazine', ['ابريزولين', 'apresoline', 'هيدرالازين', 'hydralazine', 'باروليكس', 'هايدرالازين سايجن', 'أبرولين'], 'otherAntihypertensive', 'withMeals', 'withFood', 'مع الأكل في الأوقات نفسها.', 'قد يسبب تسارع النبض والصداع.'),
  entry('دوكسازوسين', 'doxazosin', ['كاردورا', 'cardura', 'دوكسازوسين', 'doxazosin', 'يونيبروست', 'كاردورا أكس إل'], 'alphaBlocker', 'bedtime', 'beforeSleep', 'قبل النوم، وانهض من السرير ببطء.', 'هبوط الضغط عند الوقوف خاصة أول جرعة.'),
  entry('ديجوكسين', 'digoxin', ['لانوكسين', 'lanoxin', 'ديجوكسين', 'digoxin'], 'cardiacGlycoside', 'morning', 'none', 'في الوقت نفسه كل صباح؛ أخبرنا إن شعرت بغثيان أو رأيت هالات.', 'هامش أمان ضيق؛ يُراقَب النبض (لا يُعطى إن كان أقل من ٦٠) والبوتاسيوم.'),
  entry('أميودارون', 'amiodarone', ['كوردارون', 'cordarone', 'اميودارون', 'amiodarone', 'سيداكورون'], 'antiarrhythmic', 'morning', 'withFood', 'مع الإفطار، وتجنّب الشمس المباشرة.', 'تداخلات كثيرة؛ تُراقَب الغدة الدرقية والكبد والرئة.'),
  entry('إيزوسوربيد', 'isosorbide', ['ايزورديل', 'isordil', 'ايزوسوربيد', 'isosorbide', 'ايمدور', 'imdur', 'مونوكيت', 'monoket', 'أيزوبايد'], 'nitrate', 'morning', 'none', 'صباحاً، وقد يسبب صداعاً خفيفاً في البداية.', 'لا يُجمع أبداً مع أدوية الضعف الجنسي.'),
  entry('نيتروغليسرين', 'nitroglycerin', ['نيتروغليسرين', 'نيتروجليسرين', 'nitroglycerin', 'نيتروليجوال', 'nitrolingual', 'انجيسيد', 'angised', 'نتروسان', 'ريتروسين'], 'nitrate', 'anyTime', 'none', 'تحت اللسان عند ألم الصدر، واجلس قبل أخذها.', 'إن لم يزل الألم بعد جرعتين خلال ١٠ دقائق يُطلب الإسعاف.'),
  entry('سيلدينافيل', 'sildenafil', ['فياجرا', 'viagra', 'سيلدينافيل', 'sildenafil', 'وافي', 'wafi', 'مايسترو', 'maestro', 'فيرو', 'vero', 'ڨيرو', 'إكستيمنت', 'فيسوف', 'الادين', 'تكيومينت', 'كافرتا', 'ڤايريكتا', 'فيغا', 'سیلدینافیل أماروكس', 'كاماجرا', 'فيريكتيل', 'ألتاسيل', 'إيسيرا', 'Turbo', 'إريكتا', 'فيزارسين', 'فله', 'جياد', 'ریفاتیو', 'أقراض فيغا'], 'pde5Inhibitor', 'anyTime', 'none', 'قبل الحاجة بساعة، وليس مع النيترات أبداً.', 'ممنوع مع النيترات؛ حذر مع حاصرات ألفا.'),
  entry('تادالافيل', 'tadalafil', ['سياليس', 'cialis', 'تادالافيل', 'tadalafil', 'سنافي', 'snafi', 'هيروكس', 'herox', 'تابلافيل', 'tablafil', 'توليرو', 'tolero', 'موريتاد', 'ساين', 'آديست', 'Rosacil', 'Tadalo', 'لوفیرا', 'تادالافل ايڤا', 'تورلين', 'زيريو', 'Starkoprex', 'تايرا', 'Helt', 'فونتاكس', 'تيدو', 'تادل', 'ريكسوفيل', 'ريديكس', 'أسنتا', 'تادالافيل اس بي', 'Sayen', 'تادالو', 'داندكسا', 'سيالس', 'تادالافيل إيفا', 'إسكوا', 'Dandaxa', 'فالوفيل', 'هيلت', 'تاندو', 'تادافكت', 'GLOFEL', 'اڤياليس', 'كوديورو'], 'pde5Inhibitor', 'anyTime', 'none', 'في الوقت نفسه كل يوم إن كان يومياً.', 'ممنوع مع النيترات؛ يُستخدم أيضاً للبروستاتا.'),
  entry('إيفابرادين', 'ivabradine', ['بروكورالان', 'procoralan', 'ايفابرادين', 'ivabradine', 'برادڤيا', 'براديڤا'], 'otherCardiac', 'withMeals', 'withFood', 'مع الإفطار ومع العشاء.', 'يبطئ النبض؛ قد يسبب ومضات ضوئية في الرؤية.'),
  entry('تريميتازيدين', 'trimetazidine', ['فاستاريل', 'vastarel', 'تريميتازيدين', 'trimetazidine', 'فاستاريل ام ار'], 'otherCardiac', 'withMeals', 'withFood', 'مع الأكل.', 'قد يسبب أعراض باركنسون لدى كبار السن؛ يُراقَب الرجفان.'),
  entry('تيكاغريلور', 'ticagrelor', ['بريلينتا', 'brilinta', 'تيكاغريلور', 'ticagrelor', 'تورينتا', 'تيليرا', 'سورفيلور', 'تيكريلا', 'Platica', 'تاجبرو', 'إمباني', 'تيكاجريلور', 'لوتاك', 'دومسيل', 'كاتافيناك', 'براسيدو'], 'antiplatelet', 'withMeals', 'none', 'مرتين يومياً في الوقتين نفسيهما.', 'لا يُوقف دون طبيب القلب؛ ضيق النفس أثر شائع.'),
  entry('أبيكسابان', 'apixaban', ['اليكويس', 'eliquis', 'ابيكسابان', 'apixaban', 'اكسبرتا', 'experta', 'ابيكسابان الرازي', 'نوفيكسا', 'بيكسار', 'ايكسكارد', 'باكويكس', 'باكساس', 'بلاسيڤ', 'أبدكس', 'Pexapan', 'ATIQUIX', 'أبيكسبان جي بي', 'إكسارونت'], 'anticoagulant', 'withMeals', 'none', 'مرتين يومياً، صباحاً ومساءً، ولا تفوّت جرعة.', 'مضاد تخثر حديث؛ لا يحتاج INR لكن يُراقَب النزيف ووظائف الكلى.'),
  entry('ريفاروكسابان', 'rivaroxaban', ['زاريلتو', 'xarelto', 'ريفاروكسابان', 'rivaroxaban', 'بانوريف', 'banoriv', 'فاروكسا', 'varoxa', 'ريفاروكسو', 'ريفانا', 'ريفاروكسابان اس بي', 'ريفاكس', 'ريفاروكسابان كو', 'بانوراف', 'ريفاروكسابان إم بي', 'هارفيب', 'نوفاريكسان', 'زارلتو', 'ليبسا', 'زيفار', 'إكستاك', 'ريفونكس', 'روكسبان'], 'anticoagulant', 'evening', 'withFood', 'مع العشاء؛ الأكل ضروري لامتصاصه.', 'يجب أخذه مع الطعام؛ يُراقَب النزيف ووظائف الكلى.'),
  entry('دابيغاتران', 'dabigatran', ['براداكسا', 'pradaxa', 'دابيغاتران', 'dabigatran', 'DABITRAN', 'دابتران', 'برادكسا', 'ديجاترا', 'دابیڤیكس'], 'anticoagulant', 'withMeals', 'none', 'مرتين يومياً، وابلع الكبسولة كاملة.', 'لا تُفتح الكبسولة؛ تُحفظ في عبوتها الأصلية.'),
  entry('إينوكسابارين', 'enoxaparin', ['كليكسان', 'clexane', 'اينوكسابارين', 'enoxaparin', 'إندوسا', 'endosa', 'إنوكسا', 'إنهيكسا', 'فارينوكس', 'FARINOX', 'كلیكزان', 'كوجيوبيرين'], 'anticoagulant', 'anyTime', 'none', 'حقنة تحت الجلد في الوقت نفسه كل يوم.', 'يُراقَب النزيف ومكان الحقن؛ تُعدَّل مع ضعف الكلى.'),
  entry('برافاستاتين', 'pravastatin', ['ليبوستات', 'lipostat', 'برافاستاتين', 'pravastatin'], 'statin', 'bedtime', 'beforeSleep', 'قبل النوم مع كوب ماء.', 'أقل تداخلات بين الستاتينات.'),
  entry('إيزيتيميب', 'ezetimibe', ['ايزيترول', 'ezetrol', 'ايزيتيميب', 'ezetimibe', 'زيتكس', 'zetex', 'إزيكول', 'إتيميكول', 'ليبيزيت', 'إزيترول', 'ايزينتيا', 'Zavoxa'], 'otherLipid', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'يُجمع غالباً مع ستاتين.'),
  entry('فينوفايبرات', 'fenofibrate', ['ليبانثيل', 'lipanthyl', 'فينوفايبرات', 'fenofibrate', 'ليبوفريت', 'Finate', 'ليبنثيل', 'LYPFEN', 'فينوجال', 'تريكس', 'فينوفايبرات إيثيفارم'], 'fibrate', 'withMeals', 'withFood', 'مع وجبة رئيسية.', 'خطر اعتلال العضلات مع الستاتين؛ تُراقَب الكلى.'),
  entry('جيمفيبروزيل', 'gemfibrozil', ['لوبيد', 'lopid', 'جيمفيبروزيل', 'gemfibrozil'], 'fibrate', 'withMeals', 'beforeFood', 'قبل الإفطار والعشاء بنصف ساعة.', 'لا يُجمع مع الستاتين إن أمكن.'),
  entry('غليميبيرايد', 'glimepiride', ['اماريل', 'amaryl', 'غليميبيرايد', 'جليميبيرايد', 'glimepiride', 'جليم', 'glim', 'بيراميل', 'piramyl', 'جي برايد'], 'sulfonylurea', 'morning', 'withFood', 'مع الإفطار، ولا تتركها دون أكل.', 'خطر هبوط السكر إن فاتت الوجبة.'),
  entry('سيتاغليبتين', 'sitagliptin', ['جانوفيا', 'januvia', 'سيتاغليبتين', 'sitagliptin', 'جانوميت', 'janumet', 'جليبتن', 'glipten', 'سيتاجوب', 'جولين', 'ويزوفانت', 'سيتاجيا', 'سيبونتا', 'كرينتيفا', 'سيتافيا', 'ميلقلبتن', 'سيتاقلو', 'سيتا', 'سيتانوفا', 'جنوفيا', 'سيتاجين', 'جانور', 'باليفيو', 'كرونوماكس', 'سيتاميند', 'جوليستا'], 'dpp4Inhibitor', 'anyTime', 'none', 'في الوقت نفسه كل يوم مع أو بدون أكل.', 'آمن نسبياً لكبار السن؛ تُعدَّل مع ضعف الكلى.'),
  entry('فيلداغليبتين', 'vildagliptin', ['جالفس', 'galvus', 'فيلداغليبتين', 'vildagliptin', 'جالفوس ميت', 'galvusmet', 'فلداتين', 'valdatin', 'جافيلدا', 'gavilda', 'فيلجات', 'vilgat', 'Iylus', 'جالديفا', 'فيديا', 'فيلدس', 'VILDATIN', 'چاڤيلدا', 'جيوفد', 'فيتريت', 'VILTIN', 'جالرا'], 'dpp4Inhibitor', 'withMeals', 'none', 'صباحاً ومساءً.', 'يُراقَب الكبد.'),
  entry('ليناغليبتين', 'linagliptin', ['تراجينتا', 'trajenta', 'ليناغليبتين', 'linagliptin', 'لافيندا', 'lavinda', 'ديكسي', 'ليجين', 'جنتارولي', 'تراليكس', 'لينترا', 'ليبتن', 'نيولينا', 'لينكسلين', 'ليناجينت'], 'dpp4Inhibitor', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'لا يحتاج تعديلاً مع ضعف الكلى.'),
  entry('إمباغليفلوزين', 'empagliflozin', ['جارديانس', 'جاردانديا', 'jardiance', 'امباغليفلوزين', 'empagliflozin', 'جوتيرك', 'ايمبا', 'مونزیفا', 'جاردينس', 'إمباماك'], 'sglt2Inhibitor', 'morning', 'none', 'صباحاً مع كوب ماء، واشرب ماءً كافياً خلال اليوم.', 'التهابات بولية وجفاف؛ يُوقف عند المرض الحاد أو الصيام الطويل.'),
  entry('داباغليفلوزين', 'dapagliflozin', ['فورسيجا', 'forxiga', 'داباغليفلوزين', 'dapagliflozin', 'دابنزو', 'ديزيروجا', 'Dapazin', 'دابكسيجا', 'فورسدابا', 'Dapxiga', 'ديفيا', 'ديفينوس', 'ديباكسا', 'جريبدي', 'اكسيجا', 'بافازين'], 'sglt2Inhibitor', 'morning', 'none', 'صباحاً مع كوب ماء، واشرب ماءً كافياً خلال اليوم.', 'التهابات بولية وجفاف؛ يُوقف عند المرض الحاد.'),
  entry('سيماغلوتيد', 'semaglutide', ['اوزمبك', 'اوزيمبك', 'ozempic', 'ريبيلسس', 'rybelsus', 'سيماغلوتيد', 'semaglutide', 'ريبلسس'], 'glp1Agonist', 'anyTime', 'none', 'حقنة أسبوعية في اليوم نفسه؛ تناول وجبات صغيرة.', 'غثيان شائع في البداية؛ يُراقَب الجفاف وهبوط السكر مع الأنسولين.'),
  entry('ليراغلوتيد', 'liraglutide', ['فيكتوزا', 'victoza', 'ساكسيندا', 'saxenda', 'ليراغلوتيد', 'liraglutide', 'زيليسا', 'ايفونانز', 'ليجرا', 'ساكسِندا', 'فكتوزا'], 'glp1Agonist', 'anyTime', 'none', 'حقنة يومية في الوقت نفسه.', 'غثيان شائع في البداية؛ يُراقَب هبوط السكر مع الأنسولين.'),
  entry('دولاغلوتيد', 'dulaglutide', ['تروليسيتي', 'trulicity', 'دولاغلوتيد', 'dulaglutide'], 'glp1Agonist', 'anyTime', 'none', 'حقنة أسبوعية في اليوم نفسه.', 'غثيان شائع في البداية.'),
  entry('بيوغليتازون', 'pioglitazone', ['اكتوس', 'actos', 'بيوغليتازون', 'pioglitazone', 'جلادوس', 'glados', 'ليتازون'], 'otherAntidiabetic', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'يحبس السوائل؛ يُتجنب مع فشل القلب.'),
  entry('أكاربوز', 'acarbose', ['جلوكوباي', 'glucobay', 'اكاربوز', 'acarbose'], 'otherAntidiabetic', 'withMeals', 'withFood', 'مع أول لقمة من الوجبة.', 'انتفاخ وغازات شائعة؛ هبوط السكر يُعالج بالجلوكوز لا السكر العادي.'),
  entry('أموكسيسيلين', 'amoxicillin', ['اموكسيل', 'amoxil', 'اموكسيسيلين', 'amoxicillin', 'هيكونسيل', 'hiconcil', 'هايموكس', 'hymox', 'إيموكس', 'موكسيداد', 'MOXIDAD', 'اوماسيلين', 'أموكسيل فورت', 'ريموكس', 'موكسيداد فورت', 'Juvamox'], 'penicillin', 'withMeals', 'none', 'في الأوقات نفسها، وأكمل العلبة كاملة حتى لو تحسّنت.', 'يُسأل عن حساسية البنسلين؛ إسهال شائع.'),
  entry('أموكسيسيلين/كلافولانيك', 'amoxicillin-clavulanate', ['اوجمنتين', 'اوغمنتين', 'augmentin', 'كلافوكس', 'klavox', 'كورام', 'curam', 'ميجاموكس', 'megamox', 'ميجاموكس اس', 'Clavodar ES', 'كلافودار', 'JULMENTIN ES', 'JULMENTIN', 'كيورام', 'موكسيكلاف', 'سوكلاف', 'ڤۄكسلاڤ'], 'penicillin', 'withMeals', 'withFood', 'مع بداية الوجبة لتخفيف اضطراب المعدة، وأكمل العلبة.', 'يُسأل عن حساسية البنسلين؛ إسهال شائع.'),
  entry('أزيثروميسين', 'azithromycin', ['زيثروماكس', 'zithromax', 'ازيثروميسين', 'azithromycin', 'زيروماكس', 'azomycin', 'زيماكس', 'zimax', 'زيترون', 'zetron', 'أزوليد', 'أزي ونس', 'أزيماك', 'أزين', 'زيروكس', 'Zencin', 'زوسين', 'AZOMAX'], 'macrolide', 'morning', 'none', 'مرة يومياً في الوقت نفسه لثلاثة أيام غالباً.', 'يطيل QT؛ حذر مع أدوية القلب.'),
  entry('كلاريثروميسين', 'clarithromycin', ['كلاسيد', 'klacid', 'كلاريثروميسين', 'clarithromycin', 'كلاريبيوتك', 'klaribiotic', 'كلاريت', 'claritt', 'كلازن', 'clazen', 'إميمايسين', 'CLARIXIN', 'كلاريت اكس ال', 'CLAMYCIN', 'كلاريدار', 'CLAREX', 'كلير', 'كليرون', 'كلاريماك', 'CLARIDAR XL', 'كلاريدار إل', 'كلاسید إل', 'إيراسيد', 'KLARIMID'], 'macrolide', 'withMeals', 'withFood', 'مع الأكل صباحاً ومساءً، وأكمل العلبة.', 'تداخلات كثيرة: الستاتين والكولشيسين والوارفارين.'),
  entry('إريثروميسين', 'erythromycin', ['اريثروميسين', 'erythromycin', 'اريثروسين', 'erythrocin', 'اوماثروسين', 'EROMYCIN', 'ايريثرودار'], 'macrolide', 'withMeals', 'beforeFood', 'قبل الأكل بساعة.', 'اضطراب المعدة شائع؛ تداخلات مع الستاتين والوارفارين.'),
  entry('سيفالكسين', 'cephalexin', ['كيفلكس', 'keflex', 'سيفالكسين', 'cephalexin', 'اوسبكسين', 'ospexin', 'سيفاليكس', 'cephalex'], 'cephalosporin', 'withMeals', 'none', 'في الأوقات نفسها، وأكمل العلبة.', 'حذر مع حساسية البنسلين الشديدة.'),
  entry('سيفوروكسيم', 'cefuroxime', ['زينات', 'zinnat', 'سيفوروكسيم', 'cefuroxime', 'زينوكسيم', 'zinoxime', 'زينوكسيمور', 'zinoximor', 'سيروكسيم', 'سيفيوركس', 'CEFUTIL', 'داروكسيم', 'زامور', 'EMDITIL', 'U CEF', 'CEFOVEX', 'CEFUZIME', 'سیفوزیم'], 'cephalosporin', 'withMeals', 'withFood', 'بعد الأكل مباشرة لامتصاص أفضل.', 'يُؤخذ مع الطعام.'),
  entry('سيفيكسيم', 'cefixime', ['سوبراكس', 'suprax', 'سيفيكسيم', 'cefixime', 'وينكس', 'winex', 'MAGNACEF', 'ميكسيف', 'MIDIXIME', 'MIXIF', 'سفراكس', 'سوبراكس دي', 'ميديكسيم', 'سيفيم'], 'cephalosporin', 'anyTime', 'none', 'مرة يومياً في الوقت نفسه.', 'إسهال شائع.'),
  entry('ليفوفلوكساسين', 'levofloxacin', ['تافانيك', 'tavanic', 'ليفوفلوكساسين', 'levofloxacin', 'ليفوكس', 'levox', 'لافوكسين', 'lavoxin', 'نيفوتيك', 'ليفاكين', 'فيدوكسين', 'RAFLOX', 'ليفاسين', 'ايرادوسين', 'ليفونيك', 'ليفوفلكس', 'ليفوفلوكساسين ساندوز', 'ليفوكسين', 'إميفلوك', 'LEVOACT', 'برنس أوكسين', 'إفوكس', 'تاففلوكس', 'ليفوبات', 'NEVOTIC', 'ADVAQUIN', 'فيجوليف', 'ليفادور', 'فلوكسميد', 'لينوفا'], 'fluoroquinolone', 'morning', 'none', 'مع كوب ماء كبير، وبعيداً عن الحليب والكالسيوم بساعتين.', 'خطر التهاب الأوتار واضطراب السكر لدى كبار السن.'),
  entry('موكسيفلوكساسين', 'moxifloxacin', ['افيلوكس', 'avelox', 'موكسيفلوكساسين', 'moxifloxacin', 'موكسيف', 'moxive', 'ماكسيم', 'موكسيكوين', 'فياجاسين', 'موكسيفلوكس', 'أڤورس', 'ميوكساڤا', 'إليفلوكس', 'موكسيكان', 'موكسيوار', 'فلوموسين', 'أفالوكس', 'مكسيڤا'], 'fluoroquinolone', 'morning', 'none', 'مع كوب ماء كبير، وبعيداً عن مضادات الحموضة.', 'يطيل QT؛ خطر الأوتار لدى كبار السن.'),
  entry('دوكسيسيكلين', 'doxycycline', ['فيبراميسين', 'vibramycin', 'دوكسيسيكلين', 'doxycycline', 'دوكسي', 'doxy', 'تابوسين', 'tabocine', 'فبرامايسين', 'أبو دوكسي', 'دوكسيدار', 'DURADOX', 'دوكسيسين'], 'tetracycline', 'withMeals', 'withFood', 'مع الأكل وكوب ماء كبير، وابقَ جالساً نصف ساعة بعدها.', 'يهيّج المريء؛ حساسية للشمس؛ يُفصل عن الكالسيوم والحديد.'),
  entry('ميترونيدازول', 'metronidazole', ['فلاجيل', 'flagyl', 'ميترونيدازول', 'metronidazole', 'اميزول', 'amrizole', 'فلازول', 'flazol', 'ميرازول', 'mirazol', 'ريازول', 'أنازول', 'سوبرازول', 'NEGAZOLE'], 'otherAntibiotic', 'withMeals', 'withFood', 'مع الأكل، وطعم معدني في الفم طبيعي.', 'يرفع تأثير الوارفارين.'),
  entry('نيتروفورانتوين', 'nitrofurantoin', ['يوفامين', 'uvamin', 'ماكروبيد', 'macrobid', 'نيتروفورانتوين', 'nitrofurantoin', 'يوفامين ريتارد'], 'otherAntibiotic', 'withMeals', 'withFood', 'مع الأكل؛ قد يلوّن البول بالبني.', 'يُتجنب مع ضعف الكلى الملحوظ.'),
  entry('كوتريموكسازول', 'co-trimoxazole', ['سبترين', 'septrin', 'باكتريم', 'bactrim', 'كوتريموكسازول', 'co-trimoxazole', 'cotrimoxazole', 'sulfamethoxazole', 'باكتريم فورت', 'bactrim forte', 'TRIMOL', 'بلكاترين'], 'otherAntibiotic', 'withMeals', 'withFood', 'مع الأكل وكوب ماء كبير.', 'يرفع البوتاسيوم والوارفارين وخطر هبوط السكر لدى كبار السن.'),
  entry('كليندامايسين', 'clindamycin', ['دالاسين', 'dalacin', 'كليندامايسين', 'clindamycin', 'ديرما تي', 'derma-t', 'Lindacil', 'CLINDASOL', 'ديرما ت', 'كليندام', 'أفوسين', 'دلاسین تي'], 'otherAntibiotic', 'withMeals', 'none', 'مع كوب ماء كامل.', 'إسهال شديد أو مستمر يستدعي الطبيب فوراً.'),
  entry('فلوكونازول', 'fluconazole', ['ديفلوكان', 'diflucan', 'فلوكونازول', 'fluconazole', 'فلوزول', 'flozol', 'فلوكازول', 'flocazole', 'كانديور', 'candeur', 'فنزول', 'ORAMAX', 'ديوراكان', 'فنجميد', 'كانديفاست'], 'antifungal', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'تداخلات مع الوارفارين والستاتين وخافضات السكر.'),
  entry('تيربينافين', 'terbinafine', ['لاميزيل', 'lamisil', 'تيربينافين', 'terbinafine', 'لامفين', 'NEGAFEN'], 'antifungal', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'يُراقَب الكبد في العلاج الطويل.'),
  entry('نيستاتين', 'nystatin', ['نيستاتين', 'nystatin', 'ميكوستاتين', 'mycostatin', 'ريانست', 'مايكوسات', 'MIKOSTAT'], 'antifungal', 'withMeals', 'none', 'بعد الأكل؛ أبقِه في الفم قبل البلع.', 'موضعي الفعل؛ تداخلات قليلة.'),
  entry('أسيكلوفير', 'acyclovir', ['زوفيراكس', 'zovirax', 'اسيكلوفير', 'acyclovir', 'aciclovir', 'كلوفير', 'clovir', 'أسيكلوفير جي بي', 'LOVRAK', 'VIRUSTAT'], 'antiviral', 'anyTime', 'none', 'مع كوب ماء كبير، واشرب ماءً كافياً.', 'تُعدَّل الجرعة مع ضعف الكلى.'),
  entry('فالاسيكلوفير', 'valacyclovir', ['فالتركس', 'valtrex', 'فالاسيكلوفير', 'valacyclovir', 'هيربتركس', 'فالتريكس'], 'antiviral', 'anyTime', 'none', 'مع كوب ماء كبير.', 'تُعدَّل الجرعة مع ضعف الكلى؛ تشوش محتمل لدى كبار السن.'),
  entry('أوسيلتاميفير', 'oseltamivir', ['تاميفلو', 'tamiflu', 'اوسيلتاميفير', 'oseltamivir', 'Oselow', 'اوسيلتاميفير بي بي', 'اوسلتا', 'تابوفلو'], 'antiviral', 'withMeals', 'withFood', 'مع الأكل لتخفيف الغثيان، صباحاً ومساءً.', 'يُبدأ خلال ٤٨ ساعة من الأعراض.'),
  entry('ديكلوفيناك', 'diclofenac', ['فولتارين', 'voltaren', 'كتافلام', 'cataflam', 'ديكلوفيناك', 'diclofenac', 'اولفين', 'olfen', 'روماتيل', 'rofenac', 'روفيناك', 'رابيدوس', 'rapidus', 'ديفيدو', 'divido', 'تابيفلكس', 'tabiflex', 'إيفيراب', 'efirap', 'كاتافلام', 'كتافاست', 'DICLOGESIC', 'إنفلابان', 'ديكلوبيد', 'إميفناك', 'روفيناك د', 'ديكلوجيسيك ريتارد', 'أوفلام', 'فولتارين طويل', 'أنوفا', 'ديفين', 'فوتركس', 'فولتك.د', 'فولتك', 'ديكلوجيسيك', 'DOLVIC K', 'ديكلوماكس', 'أبو ديكلو', 'أكوافلام', 'ديكلاك', 'جوفلام', 'رومافن', 'فاست فلام', 'FLECTOR EP GRANULES', 'كلوفاست بي', 'كویسولف'], 'nsaid', 'withMeals', 'withFood', 'بعد الأكل مباشرة مع كوب ماء.', 'خطر قلبي وكلوي؛ أقصر مدة ممكنة لدى كبار السن.'),
  entry('نابروكسين', 'naproxen', ['نابروسين', 'naprosyn', 'نابروكسين', 'naproxen', 'بروكسين', 'proxen', 'اليف', 'aleve', 'NAPROX D.S', 'NAPROTEX'], 'nsaid', 'withMeals', 'withFood', 'بعد الأكل مباشرة مع كوب ماء.', 'يُتجنب مع الكلى والقلب ومضادات التخثر.'),
  entry('سيليكوكسيب', 'celecoxib', ['سيليبريكس', 'celebrex', 'سيليكوكسيب', 'celecoxib', 'كوكسيتاب', 'coxitab', 'ريليف', 'relif', 'دوليبز', 'بريكسيل', 'ريفكوكس', 'كوكسيدو', 'سيباتكس', 'ريجوريكسا', 'بیدیكسا', 'كوكسیسیل', 'سيليناكس', 'Qualcox', 'Relexib', 'سيبو', 'سيليا', 'سيليكت', 'فلامكس', 'FLAMEX', 'كوكسنكس'], 'nsaid', 'withMeals', 'withFood', 'مع الأكل.', 'ألطف على المعدة لكن الخطر القلبي والكلوي قائم.'),
  entry('إيتوريكوكسيب', 'etoricoxib', ['اركوكسيا', 'arcoxia', 'ايتوريكوكسيب', 'etoricoxib', 'إيتوريا', 'etoria', 'أركاتور', 'arkator', 'إيتوكسيا', 'etoxia', 'توريكوكس', 'إتوكسا', 'ايتوروكس', 'أركيسا', 'OROTIX', 'كوركس', 'توريكسيا', 'إيتوريجين', 'إيتوروما', 'أرجينتا', 'اكسيتور', 'Exitor', 'إتوكسيا', 'Correx', 'اتوكس', 'زيباكس', 'إيتوكوكسيب'], 'nsaid', 'anyTime', 'none', 'مرة يومياً مع أو بدون أكل.', 'يرفع الضغط؛ يُراقَب لدى مرضى القلب.'),
  entry('ميلوكسيكام', 'meloxicam', ['موبيك', 'mobic', 'ميلوكسيكام', 'meloxicam', 'سيليكتين', 'اوكسيامال', 'ميلوكام', 'موفن', 'كوكسيكام'], 'nsaid', 'withMeals', 'withFood', 'مع الأكل مرة يومياً.', 'طويل المفعول؛ خطر معدي وكلوي لدى كبار السن.'),
  entry('حمض الميفيناميك', 'mefenamic acid', ['بونستان', 'ponstan', 'ميفيناميك', 'mefenamic', 'يونستان', 'فينام', 'فينام فورت', 'فيناميك'], 'nsaid', 'withMeals', 'withFood', 'مع الأكل.', 'لا يُستخدم أكثر من أسبوع.'),
  entry('كيتوبروفين', 'ketoprofen', ['بروفينيد', 'profenid', 'كيتوبروفين', 'ketoprofen', 'كيتوفان', 'ketofan', 'فاستوم', 'فيناجيت'], 'nsaid', 'withMeals', 'withFood', 'مع الأكل.', 'خطر معدي أعلى من غيره؛ أقصر مدة ممكنة.'),
  entry('ترامادول', 'tramadol', ['ترامال', 'tramal', 'ترامادول', 'tramadol', 'الترام', 'ultram', 'تراماكس', 'tramax', 'نومال'], 'opioid', 'anyTime', 'withFood', 'مع الأكل، ولا تقد السيارة بعدها.', 'تشوش وتشنجات لدى كبار السن؛ خطر مع مضادات الاكتئاب والمهدئات.'),
  entry('كودايين', 'codeine', ['كودايين', 'codeine', 'سولبادين', 'solpadeine', 'بنادول كودايين', 'co-codamol', 'فيفادول بلس', 'fevadol plus', 'برودين بلس'], 'opioid', 'anyTime', 'withFood', 'مع الأكل، واشرب ماءً كافياً لتجنب الإمساك.', 'إمساك ونعاس؛ يُتجنب مع المهدئات.'),
  entry('مورفين', 'morphine', ['مورفين', 'morphine', 'ام اس تي', 'mst', 'كبريتات المورفين', 'أورامورف', 'MST Continus'], 'opioid', 'anyTime', 'none', 'في الأوقات المحددة بدقة، ولا تزد الجرعة بنفسك.', 'يُراقَب التنفس والنعاس والإمساك؛ ملين وقائي.'),
  entry('باراسيتامول + ديفينهيدرامين', 'paracetamol-diphenhydramine', ['بنادول نايت', 'panadol night', 'بنادول ليل'], 'firstGenAntihistamine', 'bedtime', 'beforeSleep', 'قبل النوم فقط، ولا تقم من السرير بسرعة.', 'يحتوي مضاد هيستامين مسبباً للتشوش؛ يُتجنب لدى مرضى الزهايمر.'),
  entry('أورفينادرين', 'orphenadrine', ['نورجيسيك', 'norgesic', 'اورفينادرين', 'orphenadrine', 'نورفلكس', 'norflex', 'میوجیسیك'], 'anticholinergic', 'withMeals', 'withFood', 'مع الأكل؛ قد يسبب جفاف الفم والنعاس.', 'مرخٍ عضلي مضاد للكولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر.'),
  entry('باكلوفين', 'baclofen', ['ليوريسال', 'lioresal', 'باكلوفين', 'baclofen', 'باكلوكان', 'باستكس', 'باستيكس', 'باكلوفين كريسينت', 'باكلوفن', 'Baclon', 'ليوريزال', 'لوانتا'], 'otherMedication', 'withMeals', 'withFood', 'مع الأكل، ولا تتوقف فجأة.', 'مرخٍ عضلي؛ الإيقاف المفاجئ يسبب تشنجات. تُعدَّل مع الكلى.'),
  entry('تيزانيدين', 'tizanidine', ['سيردالود', 'sirdalud', 'تيزانيدين', 'tizanidine', 'ريليزين', 'تيلاكس'], 'otherMedication', 'bedtime', 'none', 'قد يسبب نعاساً وهبوط ضغط؛ الأفضل مساءً.', 'مرخٍ عضلي؛ يخفض الضغط ويسبب النعاس.'),
  entry('غالانتامين', 'galantamine', ['ريمينيل', 'reminyl', 'غالانتامين', 'galantamine'], 'cholinesteraseInhibitor', 'withMeals', 'withFood', 'مع الإفطار ومع العشاء.', 'غثيان وفقدان شهية أول أسابيع؛ يُراقَب الوزن والنبض.'),
  entry('فلوكسيتين', 'fluoxetine', ['بروزاك', 'prozac', 'فلوكسيتين', 'fluoxetine', 'فلوتين', 'flutin', 'أكستين', 'اكسيتين', 'فلوكسيتيل', 'LINZ', 'ANXETIN', 'FLUOXETIN HEXAL', 'انكسیتین', 'فلوزين', 'ساليباكس', 'فلوزاك'], 'ssri', 'morning', 'none', 'صباحاً مع كوب ماء.', 'طويل المفعول؛ تداخلات كثيرة.'),
  entry('باروكسيتين', 'paroxetine', ['سيروكسات', 'seroxat', 'باكسيل', 'paxil', 'باروكسيتين', 'paroxetine', 'باروكسات', 'paroxat', 'باكسيتاب', 'paxitab', 'بارلوتين', 'أكسور', 'بادو'], 'ssri', 'morning', 'withFood', 'مع الإفطار.', 'الأكثر تأثيراً مضاداً للكولين بين SSRI؛ يُتجنب لدى مرضى الزهايمر.'),
  entry('سيتالوبرام', 'citalopram', ['سيبرام', 'cipram', 'سيتالوبرام', 'citalopram', 'لوبرام', 'ليسيتال', 'سيتالوجن', 'ديبران', 'سبرام'], 'ssri', 'morning', 'none', 'صباحاً مع كوب ماء.', 'الحد الأقصى ٢٠ ملغ بعد الـ٦٥ لأنه يطيل QT.'),
  entry('فينلافاكسين', 'venlafaxine', ['ايفكسور', 'effexor', 'فينلافاكسين', 'venlafaxine', 'فينيكس', 'venex', 'فينيكس م.م', 'إفيكسور أر', 'فيليكسيل', 'بينوفين إل', 'فيكسال أكس أر'], 'snri', 'morning', 'withFood', 'مع الإفطار.', 'قد يرفع الضغط؛ لا يُوقف فجأة.'),
  entry('دولوكسيتين', 'duloxetine', ['سيمبالتا', 'cymbalta', 'دولوكسيتين', 'duloxetine', 'موديكسا', 'modexa', 'سيمباتكس', 'سینودیكس', 'دیلاكسین', 'ديوروتين'], 'snri', 'morning', 'withFood', 'مع الإفطار، وابلع الكبسولة كاملة.', 'يُستخدم أيضاً لآلام الأعصاب؛ يُتجنب مع ضعف الكلى الشديد.'),
  entry('ميرتازابين', 'mirtazapine', ['ريميرون', 'remeron', 'ميرتازابين', 'mirtazapine', 'رازابينا', 'razapena', 'تازميرون', 'ميرزاجن', 'ميرتازا', 'ميرازين', 'رازبينا'], 'otherAntidepressant', 'bedtime', 'beforeSleep', 'قبل النوم مباشرة.', 'يزيد النعاس والشهية؛ مفيد للنوم وفقدان الوزن لدى كبار السن.'),
  entry('ترازودون', 'trazodone', ['تريتيكو', 'trittico', 'ترازودون', 'trazodone', 'ديزيريل', 'ترازودون كو'], 'otherAntidepressant', 'bedtime', 'withFood', 'بعد العشاء أو قبل النوم.', 'هبوط الضغط عند الوقوف؛ يُراقَب السقوط.'),
  entry('أميتريبتيلين', 'amitriptyline', ['تربتيزول', 'tryptizol', 'اميتريبتيلين', 'amitriptyline', 'الافيل', 'elavil', 'الاتربت'], 'tricyclic', 'bedtime', 'beforeSleep', 'قبل النوم؛ قد يسبب جفاف الفم والإمساك.', 'مضاد قوي للكولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر.'),
  entry('إيميبرامين', 'imipramine', ['توفرانيل', 'tofranil', 'ايميبرامين', 'imipramine'], 'tricyclic', 'bedtime', 'beforeSleep', 'قبل النوم.', 'مضاد قوي للكولين؛ يُتجنب لدى كبار السن.'),
  entry('كويتيابين', 'quetiapine', ['سيروكويل', 'seroquel', 'كويتيابين', 'quetiapine', 'كيتيابين', 'كويتا', 'quetta', 'كويتا إكس آر', 'ريزال', 'rezal', 'سيروجين', 'سروجين', 'كاتبن', 'كويتال', 'كيوزال', 'سيركاند', 'كاتبن أر', 'أتابينا', 'QATPEN', 'سيكويت', 'سيروكويل إل', 'Quetal', 'كويتال أر', 'إسبيرال', 'كويتا أر', 'أدازيو', 'Phreno', 'ريزال اكس ار'], 'antipsychotic', 'bedtime', 'none', 'قبل النوم؛ انهض ببطء من السرير.', 'نعاس وهبوط ضغط؛ لدى مرضى الخرف بأقل جرعة ولأقصر مدة.'),
  entry('ريسبيريدون', 'risperidone', ['ريسبيردال', 'risperdal', 'ريسبيريدون', 'risperidone', 'ريسيدرا', 'resedra', 'ريدون', 'ridon', 'ريسبيتاب', 'rispitab', 'ريسبال', 'ريسبردال', 'ريزيدون', 'كالمترول', 'سبيرو', 'PXIDONE'], 'antipsychotic', 'evening', 'none', 'مساءً في الوقت نفسه.', 'تيبّس ورجفان محتمل؛ لدى مرضى الخرف بأقل جرعة.'),
  entry('أولانزابين', 'olanzapine', ['زيبريكسا', 'zyprexa', 'اولانزابين', 'olanzapine', 'أولينزا', 'olenza', 'لابريكس', 'laprix', 'أولانزبين الرازي', 'OZAPIN', 'أولانا', 'اولازين', 'برانزا', 'بريكسال', 'أوزابين', 'زيلانزا', 'زولان'], 'antipsychotic', 'bedtime', 'none', 'قبل النوم.', 'يرفع الوزن والسكر؛ مضاد للكولين نسبياً.'),
  entry('هالوبيريدول', 'haloperidol', ['هالدول', 'haldol', 'هالوبيريدول', 'haloperidol', 'سافيناز', 'safinace'], 'antipsychotic', 'evening', 'none', 'في الوقت نفسه كل يوم.', 'تيبّس ورجفان شائعان لدى كبار السن.'),
  entry('أريبيبرازول', 'aripiprazole', ['ابيليفاي', 'abilify', 'اريبيبرازول', 'aripiprazole', 'زولندا', 'zolinda', 'أربينيا', 'arpenia', 'أربيتاب', 'arpetab', 'أريزاليرا', 'أريفاي', 'APIEXEL', 'بالثيرا', 'Zorta', 'ZINOLE', 'أروبكس', 'ABILIRAZOLE', 'أريبرو', 'أريبيكس', 'أريبكس', 'أبيليبكس', 'أبيليرازول', 'ARIPEX'], 'antipsychotic', 'morning', 'none', 'صباحاً مع أو بدون أكل.', 'أقل نعاساً؛ قد يسبب تململاً.'),
  entry('ليفيتيراسيتام', 'levetiracetam', ['كيبرا', 'keppra', 'ليفيتيراسيتام', 'levetiracetam', 'تيراتام', 'tiratam', 'ليفيتام', 'levetam', 'كيباسيتام', 'kepacetam', 'تيراسيتام', 'tiracetam', 'فاليس', 'vales', 'إبيتام', 'Vitram', 'ليراسيت', 'ليتريم', 'ايبيسول', 'نيوريتام', 'راسيتام', 'ليڤبسي', 'ايبيكس', 'ايبكس', 'إيفرام م.م', 'ليفيتام م.م', 'لافي', 'EPILYRE', 'أربيك', 'Kepavie', 'إيبيتام', 'ڤيتام', 'أنتاجرا', 'كونڤولت', 'نيوترا'], 'anticonvulsant', 'withMeals', 'none', 'صباحاً ومساءً في الوقتين نفسيهما.', 'تقلّب المزاج والعصبية أثر شائع؛ تُعدَّل مع الكلى.'),
  entry('كاربامازيبين', 'carbamazepine', ['تغريتول', 'تجريتول', 'tegretol', 'كاربامازيبين', 'carbamazepine', 'كارباليبت', 'Carbatol', 'كارباتول'], 'anticonvulsant', 'withMeals', 'withFood', 'مع الأكل في الأوقات نفسها.', 'يخفض الصوديوم ويُضعف أدوية كثيرة؛ يُراقَب بالتحليل.'),
  entry('فالبروات', 'valproate', ['ديباكين', 'depakine', 'ديباكوت', 'depakote', 'فالبروات', 'valproate', 'valproic', 'دیباكین كرونو', 'VALOPRA'], 'anticonvulsant', 'withMeals', 'withFood', 'مع الأكل، ولا تمضغ القرص.', 'يُراقَب الكبد والصفائح والرجفان.'),
  entry('لاموتريجين', 'lamotrigine', ['لاميكتال', 'lamictal', 'لاموتريجين', 'lamotrigine', 'لاميرا', 'lamira', 'سيزيت', 'لوكسول', 'Lamotrine', 'لاموتريكس', 'لاموتريجين كو'], 'anticonvulsant', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'أي طفح جلدي يستدعي الطبيب فوراً.'),
  entry('فينيتوين', 'phenytoin', ['ايبانوتين', 'epanutin', 'فينيتوين', 'phenytoin', 'ديلانتين', 'dilantin'], 'anticonvulsant', 'withMeals', 'withFood', 'مع الأكل في الوقت نفسه؛ لا تغيّر الشركة المصنعة.', 'هامش أمان ضيق؛ تداخلات كثيرة.'),
  entry('توبيراميت', 'topiramate', ['توباماكس', 'topamax', 'توبيراميت', 'topiramate', 'إيبراماكس', 'ipramax', 'ابتوب', 'أليفيو', 'توبيراميت كو', 'توليبسي', 'إبراماكس'], 'anticonvulsant', 'withMeals', 'none', 'صباحاً ومساءً، واشرب ماءً كافياً.', 'بطء التفكير والتنميل؛ حصى الكلى.'),
  entry('غابابنتين', 'gabapentin', ['نيورونتين', 'neurontin', 'غابابنتين', 'جابابنتين', 'gabapentin', 'جابتين', 'gaptin', 'نيوروبلكس', 'neuroplex', 'كونلإنتين', 'جابين', 'جابانت', 'نوليكس', 'بينتكس', 'جابنتين'], 'gabapentinoid', 'bedtime', 'none', 'ابدأ بالجرعة المسائية؛ قد يسبب نعاساً ودوخة.', 'تُعدَّل مع الكلى؛ يُفصل عن مضادات الحموضة ساعتين.'),
  entry('بريغابالين', 'pregabalin', ['ليريكا', 'lyrica', 'بريغابالين', 'بريجابالين', 'pregabalin', 'بريجاديكس', 'pregadex', 'نيرفاكس', 'nervax', 'بریجالین', 'ليرغابا', 'ليرجابا', 'ليبالين', 'جابكس', 'بريجا', 'بركس', 'Lepica', 'نيوروجاب'], 'gabapentinoid', 'bedtime', 'none', 'في الأوقات نفسها؛ قد يسبب نعاساً ودوخة.', 'تُعدَّل مع الكلى؛ تورّم الأطراف وزيادة الوزن.'),
  entry('زولبيديم', 'zolpidem', ['ستيلنوكس', 'stilnox', 'زولبيديم', 'zolpidem', 'امبيان', 'ambien', 'زولونيا', 'zolonia', 'زولبجن'], 'zDrug', 'bedtime', 'beforeSleep', 'قبل النوم مباشرة وأنت في السرير.', 'سلوكيات أثناء النوم وتشوش لدى كبار السن؛ أقصر مدة.'),
  entry('كلونازيبام', 'clonazepam', ['ريفوتريل', 'rivotril', 'كلونازيبام', 'clonazepam'], 'benzodiazepine', 'bedtime', 'beforeSleep', 'قبل النوم فقط.', 'طويل المفعول؛ خطر السقوط والتشوش لدى كبار السن.'),
  entry('برامبيكسول', 'pramipexole', ['سيفرول', 'sifrol', 'برامبيكسول', 'pramipexole', 'ميرابيكس', 'mirapex', 'دوباكسول', 'dopaxol', 'بيكسوران', 'دوباكسول بي ار'], 'dopamineAgonist', 'withMeals', 'withFood', 'مع الأكل لتخفيف الغثيان.', 'نعاس مفاجئ وهلوسة وسلوك اندفاعي محتمل.'),
  entry('روبينيرول', 'ropinirole', ['ريكويب', 'requip', 'روبينيرول', 'ropinirole'], 'dopamineAgonist', 'withMeals', 'withFood', 'مع الأكل لتخفيف الغثيان.', 'نعاس مفاجئ وهبوط ضغط.'),
  entry('راساجيلين', 'rasagiline', ['ازيلكت', 'azilect', 'راساجيلين', 'rasagiline', 'راجيلين', 'ragilin', 'رالزيو'], 'dopamineAgonist', 'morning', 'none', 'صباحاً مع كوب ماء.', 'يُتجنب مع مضادات الاكتئاب والترامادول.'),
  entry('سوماتريبتان', 'sumatriptan', ['ايميجران', 'imigran', 'سوماتريبتان', 'sumatriptan', 'سوماركس', 'اوراتاب'], 'triptan', 'anyTime', 'none', 'عند بداية نوبة الشقيقة، لا للوقاية.', 'يُتجنب مع أمراض القلب والضغط غير المنضبط.'),
  entry('بيتاهستين', 'betahistine', ['بيتاسيرك', 'betaserc', 'بيتاهستين', 'betahistine', 'لافيستينا', 'lavistina', 'بيتاڤيرت', 'بيتاجن', 'فيروتيك', 'بيتاسيرك إل', 'برتايجو', 'بيتاكويل'], 'otherMedication', 'withMeals', 'withFood', 'مع الأكل.', 'للدوار؛ حذر مع الربو وقرحة المعدة.'),
  entry('سيناريزين', 'cinnarizine', ['ستوجيرون', 'stugeron', 'سيناريزين', 'cinnarizine'], 'firstGenAntihistamine', 'withMeals', 'withFood', 'بعد الأكل؛ يسبب النعاس.', 'قد يسبب أعراض باركنسون لدى كبار السن في الاستخدام الطويل.'),
  entry('فاموتيدين', 'famotidine', ['بيبسيد', 'pepcid', 'فاموتيدين', 'famotidine', 'انتودين', 'antodine', 'FAMODAR', 'فامودار', 'فاموتیدین أماروكس'], 'h2Blocker', 'bedtime', 'none', 'قبل النوم أو قبل الوجبة بنصف ساعة.', 'تُعدَّل مع الكلى؛ تشوش محتمل لدى كبار السن بجرعات عالية.'),
  entry('رانيتيدين', 'ranitidine', ['زانتاك', 'zantac', 'رانيتيدين', 'ranitidine', 'رانتيدول', 'rantidol'], 'h2Blocker', 'bedtime', 'none', 'قبل النوم أو قبل الوجبة بنصف ساعة.', 'سُحب من أسواق كثيرة؛ يُستبدل بالفاموتيدين.'),
  entry('ألجينات ومضاد حموضة', 'alginate-antacid', ['جافيسكون', 'gaviscon', 'مالوكس', 'maalox', 'موكسال', 'moxal', 'ريني', 'rennie', 'ايبيكوجيل', 'epicogel', 'جافيسكون للاطفال والرضع', 'جافيسكون مفعول مزدوج', 'جافيسكون بنكهة النعناع', 'جافيسكون قوة مضاعفة', 'جافيسكون اكسترا سترينغث', 'جافيسكون اروجينال انيسيد'], 'antacid', 'withMeals', 'withFood', 'بعد الأكل وقبل النوم عند الحرقة.', 'يُفصل ساعتين عن المضادات الحيوية والحديد وهرمون الغدة.'),
  entry('سوكرالفات', 'sucralfate', ['اولسانيك', 'ulsanic', 'سوكرالفات', 'sucralfate', 'كارافيت', 'carafate', 'جاستروفيت'], 'antacid', 'withMeals', 'beforeFood', 'قبل الأكل بساعة وقبل النوم.', 'يرتبط بأدوية كثيرة ويمنع امتصاصها؛ يُفصل ساعتين.'),
  entry('دومبيريدون', 'domperidone', ['موتيليوم', 'motilium', 'دومبيريدون', 'domperidone', 'موتينورم', 'motinorm', 'بروكينين', 'prokinin', 'MOTILONE', 'موتيلون', 'أميستوب', 'دومبي', 'MODODOM'], 'antiemetic', 'withMeals', 'beforeFood', 'قبل الأكل بربع ساعة.', 'يطيل QT؛ أقصر مدة وأقل جرعة لدى كبار السن.'),
  entry('ميتوكلوبراميد', 'metoclopramide', ['بريمبران', 'primperan', 'ميتوكلوبراميد', 'metoclopramide', 'بلاسيل', 'plasil', 'ميتوسيل', 'metosil', 'PREMOSAN', 'بریمبیران'], 'antiemetic', 'withMeals', 'beforeFood', 'قبل الأكل بنصف ساعة.', 'حركات لا إرادية وتيبّس لدى كبار السن؛ لا يزيد عن ٥ أيام.'),
  entry('أوندانسيترون', 'ondansetron', ['زوفران', 'zofran', 'اوندانسيترون', 'ondansetron', 'اوندانس', 'ondans', 'اوندانيون', 'ondanion', 'إيماتوكس', 'imatox', 'كرومافينا', 'KROMAFINA', 'فوستران', 'زورون', 'زيمترون', 'أوندرون', 'زوفران ميلت', 'مونديل', 'قوميترون', 'فومترون', 'أونديكس', 'أندنسترون ميديس'], 'antiemetic', 'anyTime', 'none', 'قبل الجرعة المسببة للغثيان بنصف ساعة.', 'إمساك وصداع؛ يطيل QT.'),
  entry('هيوسين', 'hyoscine', ['بسكوبان', 'buscopan', 'هيوسين', 'hyoscine', 'سكوبينال', 'scopinal', 'نوسبازم', 'nospasm', 'ديفوبان', 'سبازموبان', 'هيوبان'], 'anticholinergic', 'anyTime', 'none', 'عند المغص فقط مع كوب ماء.', 'مضاد كولين؛ احتباس بول وتشوش لدى كبار السن ومرضى الزهايمر.'),
  entry('كليدينيوم/كلورديازيبوكسيد', 'clidinium-chlordiazepoxide', ['ليبراكس', 'librax', 'كليدينيوم', 'clidinium'], 'anticholinergic', 'withMeals', 'beforeFood', 'قبل الأكل بنصف ساعة.', 'يجمع مهدئاً ومضاد كولين؛ غير مناسب لكبار السن.'),
  entry('ميبيفيرين', 'mebeverine', ['دوسباتالين', 'duspatalin', 'ميبيفيرين', 'mebeverine', 'كولوفيرين', 'coloverin', 'فيرين', 'verine', 'فيرين اس ار', 'verine sr', 'ميباجن', 'بيفاكول', 'DUSPAMEN', 'دوسبامين', 'ميفا', 'میفا أر', 'فيرين م.م'], 'otherGastro', 'withMeals', 'beforeFood', 'قبل الأكل بـ٢٠ دقيقة.', 'مضاد تشنج للقولون؛ تداخلات قليلة.'),
  entry('لوبيراميد', 'loperamide', ['ايموديوم', 'imodium', 'لوبيراميد', 'loperamide', 'إيموديوم فوري'], 'otherGastro', 'anyTime', 'none', 'بعد كل إسهال مع كوب ماء، ولا تزد عن ٤ أقراص يومياً.', 'يُوقف إن استمر الإسهال يومين أو ظهرت حمى.'),
  entry('لاكتولوز', 'lactulose', ['دوفالاك', 'duphalac', 'لاكتولوز', 'lactulose', 'لاكسولاك', 'laxolac', 'إيزيلاكس', 'ezilax', 'لاكتيلوز', 'لاكسیلوز', 'SOFLAX', 'كولاكس'], 'laxative', 'morning', 'none', 'صباحاً مع كوب ماء أو عصير.', 'يحتاج يومين للمفعول؛ انتفاخ شائع.'),
  entry('ماكروغول', 'macrogol', ['موفيكول', 'movicol', 'ماكروغول', 'macrogol', 'فورلاكس', 'forlax', 'LAXO', 'ايولاكس'], 'laxative', 'morning', 'none', 'كيس مذاب في كوب ماء صباحاً.', 'آمن للاستخدام الطويل؛ يُراقَب الجفاف.'),
  entry('بيساكوديل', 'bisacodyl', ['دلكولاكس', 'dulcolax', 'بيساكوديل', 'bisacodyl', 'دولكولاكس', 'LAXOCODYL'], 'laxative', 'bedtime', 'beforeSleep', 'قبل النوم ليعمل صباحاً، ولا تمضغ القرص.', 'للاستخدام القصير فقط؛ مغص محتمل.'),
  entry('سنا', 'senna', ['سينوكوت', 'senokot', 'سنا', 'senna', 'بورسين', 'pursennid', 'لاكسترول', 'بيكونيس', 'أجولاكس'], 'laxative', 'bedtime', 'beforeSleep', 'قبل النوم ليعمل صباحاً.', 'للاستخدام القصير؛ قد يخفض البوتاسيوم مع الإفراط.'),
  entry('سيميثيكون', 'simethicone', ['ديسفلاتيل', 'disflatyl', 'سيميثيكون', 'simethicone', 'فلاتيديل', 'flatidyl', 'فلاتيكون', 'توميز مستحلب', 'SALINAL', 'ديفلات'], 'otherGastro', 'withMeals', 'withFood', 'بعد الأكل وقبل النوم للغازات.', 'لا يُمتص؛ آمن.'),
  entry('حمض أورسوديوكسيكوليك', 'ursodeoxycholic acid', ['اورسوفالك', 'ursofalk', 'اورسو', 'urso', 'ursodiol', 'أورسوديول كو'], 'otherGastro', 'bedtime', 'withFood', 'مع العشاء أو قبل النوم.', 'يُفصل عن مضادات الحموضة ساعتين.'),
  entry('سالبوتامول', 'salbutamol', ['فنتولين', 'ventolin', 'سالبوتامول', 'salbutamol', 'albuterol', 'بخاخ الربو', 'برونكوڤـينت', 'برونكوفنت', 'ليرهاسا', 'أزماديل', 'فنتولين مستنشق', 'فنتولين إيفوهيلر', 'BUTALIN', 'سالبيوليز', 'فاركولين'], 'bronchodilator', 'anyTime', 'none', 'بخّتان عند ضيق النفس؛ انتظر دقيقة بين البخّتين.', 'إن احتاجه أكثر من مرتين أسبوعياً يُراجع الطبيب. رجفة وخفقان محتملان.'),
  entry('تيوتروبيوم', 'tiotropium', ['سبيريفا', 'spiriva', 'تيوتروبيوم', 'tiotropium', 'تيوجيفا', 'تيوتروبيوم إيفا', 'تريوفا', 'تيومست'], 'bronchodilator', 'morning', 'none', 'استنشاق واحد صباحاً في الوقت نفسه.', 'جفاف الفم شائع؛ حذر مع تضخم البروستاتا والجلوكوما.'),
  entry('بوديزونيد/فورموتيرول', 'budesonide-formoterol', ['سيمبيكورت', 'symbicort', 'بوديزونيد', 'budesonide', 'بولميكورت', 'pulmicort', 'بوفوميكس إيزيهيلر', 'سيمبيكورت تيربوهيلر'], 'inhaledCorticosteroid', 'withMeals', 'none', 'صباحاً ومساءً، واغسل فمك بعد كل استخدام.', 'المضمضة تمنع فطريات الفم وبحّة الصوت.'),
  entry('فلوتيكازون/سالميتيرول', 'fluticasone-salmeterol', ['سيريتايد', 'seretide', 'فلوتيكازون', 'fluticasone', 'فليكسوتايد', 'flixotide', 'فليكسونيز', 'flixonase', 'افاميس', 'avamys', 'كومبي ويف انستاهيلر', 'رولينيوم', 'كومبیویف إف', 'سيروفلو', 'سيريتايد إيفوهيلر', 'سيريتايد ديسكس'], 'inhaledCorticosteroid', 'withMeals', 'none', 'صباحاً ومساءً، واغسل فمك بعد كل استخدام.', 'المضمضة تمنع فطريات الفم.'),
  entry('موميتازون', 'mometasone', ['نازونكس', 'nasonex', 'موميتازون', 'mometasone', 'الكوم', 'elocom', 'تابونيكس', 'tabunex', 'تابونكس', 'موميتازون دواء هيلث', 'ديفونكس', 'مومت', 'Nosco', 'ميتاز', 'مومينكس', 'أفوكوم'], 'inhaledCorticosteroid', 'morning', 'none', 'بخّة في كل فتحة أنف صباحاً.', 'نزيف أنفي خفيف محتمل.'),
  entry('مونتيلوكاست', 'montelukast', ['سينجولير', 'singulair', 'مونتيلوكاست', 'montelukast', 'مونتيلو', 'montelo', 'مونتيل', 'montel', 'ايرفاست', 'airfast', 'مونتاس', 'REOVAIR', 'يوكير', 'برونكاست', 'ليوكير', 'أوليير', 'تيلوجي', 'برونكاست أطفال', 'ليوكاست', 'ليتنو', 'MONTEK', 'أونستيرا', 'مونتيليوكاست دواء هيلث', 'سنقولير', 'سنقولير للأطفال', 'مونتلير تأخذ فى', 'مونكاس', 'ANTIKAST', 'موترينكس', 'برونكوفاست', 'LEUKAIR', 'EMCAST', 'مونتلوكاست عبدي'], 'leukotriene', 'bedtime', 'beforeSleep', 'قبل النوم.', 'تغيّرات المزاج والأحلام المزعجة تستدعي المراجعة.'),
  entry('لوراتادين', 'loratadine', ['كلاريتين', 'claritine', 'claritin', 'لوراتادين', 'loratadine', 'لورين', 'lorine', 'TIDILOR', 'لورينFM', 'LORANO', 'لوراماكس', 'لوراهست', 'لوراداي', 'لوهست', 'كلارا', 'LOJOUR', 'لوراداد', 'تيديلور', 'لورا اف ام'], 'secondGenAntihistamine', 'anyTime', 'none', 'مرة يومياً في الوقت نفسه.', 'البديل الآمن لمضادات الهيستامين القديمة لدى كبار السن.'),
  entry('ديسلوراتادين', 'desloratadine', ['ايريوس', 'aerius', 'ديسلوراتادين', 'desloratadine', 'نيورين', 'neorin', 'RINA', 'لوريتا', 'ديستامين', 'ديسلن', 'لورينكس', 'Celer', 'DARINE', 'ديسلوراتادين جينيفارم', 'باتلور', 'لورادين', 'Dorius', 'لوريس', 'Lorius', 'لوراديل', 'أيريس', 'ديسلور', 'دوريوس', 'AERIALLERG'], 'secondGenAntihistamine', 'anyTime', 'none', 'مرة يومياً في الوقت نفسه.', 'غير مسبب للنعاس غالباً.'),
  entry('سيتيريزين', 'cetirizine', ['زيرتك', 'zyrtec', 'سيتيريزين', 'cetirizine', 'سيتريزين', 'أرتيز', 'artiz', 'سيتاليرج', 'cetallerg', 'ریزینو', 'زيرتازين', 'FINALLERG', 'اومسيت', 'زيرتيك', 'فيناليرج', 'سيترين', 'CETRALON'], 'secondGenAntihistamine', 'evening', 'none', 'مساءً لأنه قد يسبب نعاساً خفيفاً.', 'تُعدَّل مع الكلى.'),
  entry('ليفوسيتيريزين', 'levocetirizine', ['زيزال', 'xyzal', 'ليفوسيتيريزين', 'levocetirizine', 'ليزال', 'lezal', 'زوليكس', 'zolix', 'ليال', 'إل ست', 'L CET', 'LAYAL', 'ليڤار', 'ليفوزال', 'أليرتك', 'زايزال', 'ليفوزين', 'زولكس', 'Levozal', 'Levozyrt'], 'secondGenAntihistamine', 'evening', 'none', 'مساءً.', 'تُعدَّل مع الكلى.'),
  entry('فيكسوفينادين', 'fexofenadine', ['تلفاست', 'telfast', 'allegra', 'فيكسوفينادين', 'fexofenadine', 'فيكسودين', 'fexodine', 'فكسوتل', 'فينادكس', 'زوفين', 'فكسوفين'], 'secondGenAntihistamine', 'anyTime', 'none', 'مع كوب ماء، لا مع العصير.', 'عصائر الفواكه تقلل امتصاصه.'),
  entry('هيدروكسيزين', 'hydroxyzine', ['اتاراكس', 'atarax', 'هيدروكسيزين', 'hydroxyzine', 'ھیدروكسیزین دایھایدروكلوراید سوطیما'], 'firstGenAntihistamine', 'bedtime', 'none', 'يسبب النعاس؛ الأفضل مساءً.', 'مضاد كولين؛ يُتجنب لدى كبار السن ومرضى الزهايمر.'),
  entry('بروميثازين', 'promethazine', ['فينيرجان', 'phenergan', 'بروميثازين', 'promethazine', 'بروميتين', 'HISTALOC'], 'firstGenAntihistamine', 'bedtime', 'none', 'يسبب النعاس؛ الأفضل مساءً.', 'مضاد كولين قوي؛ يُتجنب لدى كبار السن.'),
  entry('ديمينهيدرينات', 'dimenhydrinate', ['درامامين', 'dramamine', 'ديمينهيدرينات', 'dimenhydrinate', 'DIZINIL'], 'firstGenAntihistamine', 'anyTime', 'none', 'قبل السفر بنصف ساعة؛ يسبب النعاس.', 'مضاد كولين؛ تشوش لدى كبار السن.'),
  entry('سودوإيفيدرين', 'pseudoephedrine', ['سودافيد', 'sudafed', 'سودوايفيدرين', 'pseudoephedrine', 'كلارينيز', 'clarinase', 'تلفاست دي', 'telfast-d', 'ادفيل كولد', 'advil cold', 'لورينيز', 'lorinase', 'فيفادول ساينس', 'fevadol sinus', 'فيفادول كولد آند فلو', 'fevadol cold & flu', 'فلوتاب', 'flutab', 'سابوفين لنزلات البرد', 'sapofen cold & flu', 'بروف', 'prof', 'مينتكس', 'mentex', 'أكتودریل', 'يونيفيد د.م', 'يونيفيد', 'تريبوفيد', 'تريبوفيد دي', 'بانادول كولد وفلو', 'راينوفد', 'راينوفد بلاس', 'راينوفد مزيل البلغم', 'Fedlora', 'فيفادول البرد والإنفلونزا', 'SEDOFAN', 'فلودريكس', 'FLUMED DM PAED', 'ديفونيز', 'ADOL ALLERGY SINUS', 'ADOL COLD CAPLET', 'روبيتوسين اف', 'أليرجيتين', 'لورينيز د', 'ADOL SINUS', 'تريبوفيد إكسبكتورنت', 'رينا اكسترا', 'بانادول سينس', 'منتكس'], 'decongestant', 'morning', 'none', 'صباحاً؛ قد يسبب أرقاً إن أُخذ مساءً.', 'يرفع الضغط والنبض؛ يُتجنب مع الضغط والقلب والبروستاتا.'),
  entry('ديكستروميثورفان', 'dextromethorphan', ['ديكستروميثورفان', 'dextromethorphan', 'توسكان', 'tusskan', 'روبيتوسين', 'robitussin', 'دواء كحه', 'شراب كحه', 'كافوسيد', 'kafosed', 'ريافان', 'دكستروكف', 'رومين'], 'otherMedication', 'bedtime', 'none', 'قبل النوم لتهدئة الكحة الجافة.', 'يُتجنب مع مضادات الاكتئاب والميمانتين.'),
  entry('كاربيمازول', 'carbimazole', ['نيوميركازول', 'neomercazole', 'كاربيمازول', 'carbimazole', 'methimazole'], 'antithyroid', 'morning', 'none', 'صباحاً في الوقت نفسه.', 'التهاب الحلق أو الحمى تستدعي تحليل الدم فوراً.'),
  entry('ألوبيورينول', 'allopurinol', ['زيلوريك', 'zyloric', 'الوبيورينول', 'allopurinol', 'نو يوريك', 'no-uric', 'لوريك', 'نور يوريك', 'Purout'], 'antigout', 'withMeals', 'withFood', 'بعد الأكل مع كوب ماء كبير.', 'أي طفح جلدي يستدعي الإيقاف والطبيب فوراً؛ تُعدَّل مع الكلى.'),
  entry('كولشيسين', 'colchicine', ['كولشيسين', 'colchicine', 'كولشيكوم', 'colchicum', 'كولسين', 'colcin'], 'antigout', 'anyTime', 'none', 'مع كوب ماء؛ أوقفه إن بدأ الإسهال.', 'هامش أمان ضيق؛ خطر مع كلاريثروميسين والستاتين.'),
  entry('فيبوكسوستات', 'febuxostat', ['ادينوريك', 'adenuric', 'فيبوكسوستات', 'febuxostat', 'أجاوت', 'agout', 'Urago', 'جاوتيكس', 'فيفوكس', 'Resilia', 'دونيفوكسات', 'زوكستا', 'ديكريست', 'يوكسوريت'], 'antigout', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'حذر مع أمراض القلب.'),
  entry('أليندرونات', 'alendronate', ['فوساماكس', 'fosamax', 'اليندرونات', 'alendronate', 'اوستيوفوس', 'osteofos', 'ليندوماكس', 'lendomax', 'أليندرونات ساندوز'], 'bisphosphonate', 'morning', 'emptyStomach', 'أول ما تصحو مع كوب ماء كبير، وابقَ واقفاً أو جالساً نصف ساعة دون أكل.', 'أسبوعي غالباً؛ يُؤخذ على الريق ويُفصل عن الكالسيوم والقهوة.'),
  entry('ريزيدرونات', 'risedronate', ['اكتونيل', 'actonel', 'ريزيدرونات', 'risedronate'], 'bisphosphonate', 'morning', 'emptyStomach', 'أول ما تصحو مع كوب ماء كبير، وابقَ منتصباً نصف ساعة.', 'يُؤخذ على الريق ويُفصل عن الكالسيوم.'),
  entry('إيباندرونات', 'ibandronate', ['بونفيفا', 'bonviva', 'boniva', 'ايباندرونات', 'ibandronate'], 'bisphosphonate', 'morning', 'emptyStomach', 'مرة شهرياً أول ما تصحو، وابقَ منتصباً ساعة.', 'شهري؛ يُؤخذ على الريق.'),
  entry('بريدنيزولون', 'prednisolone', ['بريدنيزولون', 'prednisolone', 'prednisone', 'ديلتاكورتريل', 'deltacortril', 'سولوبريد', 'solupred', 'برينا', 'prena', 'ريسليفا', 'ريدي', 'Zylone', 'بريلون', 'جوبيزون', 'GUPISONE', 'بريدو', 'إيزولون'], 'corticosteroid', 'morning', 'withFood', 'مع الإفطار دفعة واحدة، ولا تتوقف فجأة.', 'يرفع السكر والضغط؛ لا يُوقف فجأة بعد أسبوعين.'),
  entry('ديكساميثازون', 'dexamethasone', ['ديكساميثازون', 'dexamethasone', 'ديكادرون', 'decadron', 'فورتيكورتين', 'fortecortin', 'أدريكسا', 'adrixa', 'ديمزون', 'ديكساميثازون صوديوم فوسفات', 'تيكاتروم'], 'corticosteroid', 'morning', 'withFood', 'مع الإفطار.', 'يرفع السكر بشدة؛ أرق وتقلّب مزاج.'),
  entry('هيدروكورتيزون', 'hydrocortisone', ['هيدروكورتيزون', 'hydrocortisone', 'سولوكورتيف', 'solu-cortef', 'كورتيديرم', 'cortiderm', 'إيكوتريف', 'ikotref', 'كورتيدا', 'هيدروزون'], 'corticosteroid', 'morning', 'withFood', 'الجرعة الأكبر صباحاً مع الإفطار.', 'لا يُوقف فجأة؛ تُضاعف الجرعة عند المرض بتعليمات الطبيب.'),
  entry('ميثوتريكسات', 'methotrexate', ['ميثوتريكسات', 'methotrexate', 'تراكسات', 'traxate', 'تريكسال', 'trexall', 'ميتوجيكت', 'metoject', 'روكسار', 'Jylamvo', 'تركسان'], 'immunosuppressant', 'anyTime', 'none', 'مرة واحدة في الأسبوع فقط، في اليوم نفسه.', 'خطأ الجرعة اليومية قاتل؛ يُؤخذ مع حمض الفوليك ويُراقَب الدم والكبد.'),
  entry('أزاثيوبرين', 'azathioprine', ['ايموران', 'imuran', 'ازاثيوبرين', 'azathioprine', 'أزاثيوبرين كو'], 'immunosuppressant', 'withMeals', 'withFood', 'مع الأكل.', 'يُراقَب الدم؛ خطر مع ألوبيورينول.'),
  entry('تامسولوسين', 'tamsulosin', ['اومنيك', 'omnic', 'تامسولوسين', 'tamsulosin', 'فلوماكس', 'flomax', 'بروستا تاب', 'prosta-tab', 'تاموسيمب', 'هارنال', 'اومنك اوكاس', 'نوستام', 'تامفركس', 'اوكسينتيل', 'جامسیت'], 'alphaBlocker', 'evening', 'withFood', 'بعد العشاء في الوقت نفسه، وانهض ببطء.', 'دوخة عند الوقوف؛ يُخبَر طبيب العيون قبل عملية الساد.'),
  entry('ألفوزوسين', 'alfuzosin', ['زاترال', 'xatral', 'الفوزوسين', 'alfuzosin', 'يوريتاب', 'uritab', 'هاي آلفا', 'يوريتاب إل', 'كزاترال إل', 'زيفورا اكس ال', 'ابو الفوزوسين'], 'alphaBlocker', 'evening', 'withFood', 'بعد العشاء مباشرة.', 'دوخة عند الوقوف.'),
  entry('فيناسترايد', 'finasteride', ['بروسكار', 'proscar', 'فيناسترايد', 'finasteride', 'بروبيشيا', 'propecia', 'فينيسكار', 'finiscar', 'فيناسيد', 'بروھیر', 'PROSNORM', 'روسوليكس', 'ألوكار'], 'fiveAlphaReductase', 'anyTime', 'none', 'في الوقت نفسه كل يوم.', 'يحتاج ٦ أشهر للمفعول؛ يخفض PSA إلى النصف.'),
  entry('دوتاسترايد', 'dutasteride', ['افودارت', 'avodart', 'دوتاسترايد', 'dutasteride', 'دودارت', 'duodart', 'دوستا', 'ديوسيركس'], 'fiveAlphaReductase', 'anyTime', 'none', 'في الوقت نفسه كل يوم، وابلع الكبسولة كاملة.', 'يحتاج ٦ أشهر للمفعول.'),
  entry('سوليفيناسين', 'solifenacin', ['فيزيكير', 'vesicare', 'سوليفيناسين', 'solifenacin', 'ليفانس', 'lifance', 'سوليفيتاب', 'solifetab', 'يوريلاكس', 'urilax', 'فيلواب', 'يورولف', 'فنسولن', 'سولفيسان', 'بالومار', 'فيسلو', 'ديرجت', 'Dergit', 'فيزينور', 'سوليترول', 'كينزي'], 'anticholinergic', 'anyTime', 'none', 'مع كوب ماء في الوقت نفسه.', 'مضاد كولين للمثانة؛ يُضعف أدوية الزهايمر ويسبب الإمساك.'),
  entry('ميرابيغرون', 'mirabegron', ['بيتميجا', 'betmiga', 'myrbetriq', 'ميرابيغرون', 'mirabegron', 'ميرافيجور'], 'otherMedication', 'anyTime', 'none', 'مع كوب ماء، وابلع القرص كاملاً.', 'بديل غير مضاد للكولين لفرط نشاط المثانة؛ قد يرفع الضغط.'),
  entry('فيتامين ب١٢', 'vitamin b12', ['ب12', 'b12', 'فيتامين ب12', 'vitamin b12', 'سيانوكوبالامين', 'cyanocobalamin', 'ميثيل كوبالامين', 'methylcobalamin', 'نيوروبيون', 'neurobion', 'ديبوفيت', 'depovit', 'ريستين', 'restain'], 'supplement', 'morning', 'none', 'صباحاً مع الإفطار.', 'ينقص مع الميتفورمين والأوميبرازول الطويل؛ آمن.'),
  entry('حمض الفوليك', 'folic acid', ['فوليك', 'folic', 'حمض الفوليك', 'folic acid', 'فوليكوم', 'folicum', 'فولتاب', 'foltab', 'رافول', 'حامض الفوليك', 'بيفولفيت'], 'supplement', 'morning', 'none', 'صباحاً مع الإفطار.', 'يُؤخذ في غير يوم الميثوتريكسات.'),
  entry('فيتامين سي', 'vitamin c', ['فيتامين سي', 'فيتامين ج', 'vitamin c', 'ريدوكسون', 'redoxon', 'سيفيت', 'cevit', 'ascorbic', 'سيفيتيل'], 'supplement', 'withMeals', 'withFood', 'مع الأكل.', 'يحسّن امتصاص الحديد؛ جرعات عالية قد تسبب حصى الكلى.'),
  entry('فيتامين ب المركب', 'vitamin b complex', ['فيتامين ب', 'vitamin b', 'ب كومبلكس', 'b complex', 'بيكوزيم', 'becozyme', 'بيكو', 'beco', 'نيورو بي', 'neuro-b', 'فيتانيرف', 'vitanerve'], 'supplement', 'morning', 'withFood', 'مع الإفطار؛ قد يلوّن البول بالأصفر.', 'آمن.'),
  entry('ميلاتونين', 'melatonin', ['ميلاتونين', 'melatonin', 'سيركادين', 'circadin'], 'supplement', 'bedtime', 'beforeSleep', 'قبل النوم بساعة.', 'خيار أأمن للنوم لدى كبار السن من المنوّمات.'),
  entry('كو إنزيم كيو١٠', 'coenzyme q10', ['كو انزيم', 'coenzyme', 'q10', 'كيو10', 'coq10'], 'supplement', 'withMeals', 'withFood', 'مع وجبة فيها دهون.', 'قد يقلل تأثير الوارفارين قليلاً.'),
  entry('بروبيوتيك', 'probiotic', ['بروبيوتيك', 'probiotic', 'لاكتيول', 'lacteol', 'انتيروجرمينا', 'enterogermina', 'FLORATIL'], 'supplement', 'withMeals', 'withFood', 'مع الأكل، وبعيداً عن المضاد الحيوي بساعتين.', 'آمن.'),
  entry('مغنيسيوم', 'magnesium', ['مغنيسيوم', 'ماغنيسيوم', 'magnesium', 'ماجنيسيوم', 'ماج', 'mag', 'إبيماج'], 'mineral', 'evening', 'withFood', 'مع العشاء.', 'يُفصل عن المضادات الحيوية وهرمون الغدة؛ إسهال بجرعات عالية.'),
  entry('زنك', 'zinc', ['زنك', 'زينك', 'zinc', 'اوكتوزنك', 'octozinc', 'سولفازنك', 'solvazinc'], 'mineral', 'withMeals', 'withFood', 'مع الأكل حتى لا يسبب غثياناً.', 'يُفصل عن المضادات الحيوية والحديد.'),
  entry('متعدد الفيتامينات', 'multivitamin', ['سنتروم', 'centrum', 'ملتي فيتامين', 'multivitamin', 'فيتامينات', 'multivitamins', 'سوبرادين', 'supradyn', 'فاروفيت', 'pharovit', 'فيتاجلوبين', 'vitaglobin'], 'mineral', 'withMeals', 'withFood', 'مع الإفطار أو الغداء.', 'يحتوي معادن تقلل امتصاص هرمون الغدة والمضادات الحيوية؛ يُفصل.'),
  entry('كلوريد البوتاسيوم', 'potassium chloride', ['بوتاسيوم', 'potassium', 'سلو كي', 'slow-k', 'كاليوم', 'kalium', 'بوتاسيوم كلورايد ستيرايدز', 'بوتاسيوم كلورايد'], 'potassium', 'withMeals', 'withFood', 'مع الأكل وكوب ماء كبير.', 'يُراقَب بالتحليل؛ خطر مع أدوية الضغط والمدرّات الموفّرة.'),
  entry('فارينيكلين', 'varenicline', ['شامبكس', 'champix', 'chantix', 'فارينيكلين', 'varenicline', 'مارفي', 'marvi', 'فارلين', 'Varlin', 'هيروكان', 'فارينيكلين كيورو', 'فارينابكس', 'سيجابيكس', 'سيرنا', 'سيموكويت', 'فارینكس', 'فارنيل', 'فيكوت'], 'otherMedication', 'withMeals', 'withFood', 'بعد الأكل مع كوب ماء.', 'غثيان وأحلام غريبة؛ تُراقَب تقلبات المزاج.'),
  entry('بيراسيتام', 'piracetam', ['نوتروبيل', 'nootropil', 'بيراسيتام', 'piracetam'], 'otherMedication', 'withMeals', 'withFood', 'مع الأكل.', 'تُعدَّل مع الكلى.'),
  // أسماء سعودية من كتالوجات الشركات المحلية (تبوك الدوائية وسبيماكو) وقائمة الأدوية البشرية لهيئة الغذاء والدواء.
  entry('أملوديبين/فالسارتان', 'amlodipine-valsartan', ['أملوفان', 'amlovan', 'لوتيفان', 'lotevan', 'إكسفورج', 'exforge', 'أملوديبين فالسارتان'], 'arb', 'morning', 'none', 'في الوقت نفسه كل صباح، مع الأكل أو بدونه.', 'تركيبة ضغط ثنائية؛ تُراقَب الدوخة وتورم الكاحل والبوتاسيوم.'),
  entry('أملوديبين/فالسارتان/هيدروكلوروثيازيد', 'amlodipine-valsartan-hctz', ['أملوفان اتش سي تي', 'amlovan hct', 'لوتيفان بلس', 'lotevan plus', 'إكسفورج اتش سي تي', 'exforge hct'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء؛ فيها مدرّ فلا تأخذها مساءً.', 'ثلاثية للضغط مع مدرّ؛ تُراقَب الكلى والبوتاسيوم والجفاف.'),
  entry('أولميسارتان/أملوديبين', 'olmesartan-amlodipine', ['أولميكسا', 'olmexa', 'سيفيتنس', 'sevitense', 'أولميسارتان أملوديبين'], 'arb', 'morning', 'none', 'في الوقت نفسه كل صباح.', 'تركيبة ضغط ثنائية؛ تُراقَب الدوخة وتورم الكاحل.'),
  entry('أولميسارتان/أملوديبين/هيدروكلوروثيازيد', 'olmesartan-amlodipine-hctz', ['أولميكسا بلس', 'أولميكسا بلص', 'olmexa plus', 'سيفيتنس بلس', 'sevitense plus'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء؛ فيها مدرّ فلا تأخذها مساءً.', 'ثلاثية للضغط مع مدرّ؛ تُراقَب الكلى والبوتاسيوم.'),
  entry('أولميسارتان/هيدروكلوروثيازيد', 'olmesartan-hctz', ['نورماتيك بلس', 'normatec plus', 'أولميتيك بلس', 'olmetec plus'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'ARB مع مدرّ؛ تُراقَب الكلى والبوتاسيوم.'),
  entry('فالسارتان/هيدروكلوروثيازيد', 'valsartan-hctz', ['كوفاليستا', 'co-valista', 'كو تابوفان', 'co-tabuvan', 'كو ديوفان', 'co-diovan'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'ARB مع مدرّ؛ تُراقَب الكلى والبوتاسيوم والجفاف.'),
  entry('لوسارتان/هيدروكلوروثيازيد', 'losartan-hctz', ['سورتيفا اتش', 'سورتيفا h', 'sortiva h', 'سورتيفا-اتش', 'هايزار', 'hyzaar'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'ARB مع مدرّ؛ تُراقَب الكلى والبوتاسيوم.'),
  entry('كانديسارتان/هيدروكلوروثيازيد', 'candesartan-hctz', ['كانديزا بلس', 'candeza plus', 'أتاكاند بلس', 'atacand plus'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'ARB مع مدرّ؛ تُراقَب الكلى والبوتاسيوم.'),
  entry('إربيسارتان/هيدروكلوروثيازيد', 'irbesartan-hctz', ['كوإربيتل', 'كو إربيتل', 'co-irbetel', 'إيروفيل بلس', 'irovel plus', 'كو أبروفيل', 'co-aprovel'], 'arb', 'morning', 'none', 'صباحاً مع كوب ماء.', 'ARB مع مدرّ؛ تُراقَب الكلى والبوتاسيوم.'),
  entry('إربيسارتان/أملوديبين', 'irbesartan-amlodipine', ['فاسكوفيل', 'vascovel'], 'arb', 'morning', 'none', 'في الوقت نفسه كل صباح.', 'تركيبة ضغط ثنائية؛ تُراقَب الدوخة وتورم الكاحل.'),
  entry('تيلميسارتان/أملوديبين', 'telmisartan-amlodipine', ['كوفاتيل', 'covatel', 'تويناستا', 'twynsta'], 'arb', 'morning', 'none', 'في الوقت نفسه كل صباح.', 'تركيبة ضغط ثنائية؛ تُراقَب الدوخة وتورم الكاحل.'),
  entry('بيريندوبريل/أملوديبين', 'perindopril-amlodipine', ['بروفيندا بلس', 'provinda plus', 'تينوريل بلس', 'tenoryl plus', 'tenoril plus', 'كوفرسيل بلس', 'coveram'], 'aceInhibitor', 'morning', 'beforeFood', 'صباحاً قبل الإفطار.', 'مثبط ACE مع أملوديبين؛ سعال جاف محتمل، تُراقَب الكلى والبوتاسيوم.'),
  entry('سيلوستازول', 'cilostazol', ['فانكاتا', 'fancata', 'بليتال', 'pletal', 'سيلوستازول', 'cilostazol'], 'antiplatelet', 'anyTime', 'emptyStomach', 'قبل الأكل بنصف ساعة أو بعده بساعتين، مرتين يومياً.', 'لألم الساق عند المشي؛ ممنوع مع قصور القلب، ويزيد النزيف مع مضادات الصفائح.'),
  entry('فاردينافيل', 'vardenafil', ['إيريفارد', 'erevard', 'ليفيترا', 'levitra', 'فاردينافيل', 'vardenafil', 'FANVIL', 'ڤاردينافيل إيڤا', 'بينترو', 'DEVARIN', 'ديفارين'], 'pde5Inhibitor', 'anyTime', 'none', 'قبل الحاجة بساعة، وليس أكثر من مرة يومياً.', 'ممنوع مع النيترات؛ حذر مع حاصرات ألفا.'),
  entry('أفانافيل', 'avanafil', ['فانترا', 'vantra', 'سبيدرا', 'spedra', 'أفانافيل', 'avanafil'], 'pde5Inhibitor', 'anyTime', 'none', 'قبل الحاجة بنصف ساعة، وليس أكثر من مرة يومياً.', 'ممنوع مع النيترات؛ حذر مع حاصرات ألفا.'),
  entry('دابوكستين', 'dapoxetine', ['لجام', 'lejam', 'بريليجي', 'priligy', 'دابوكستين', 'dapoxetine', 'Veval', 'دابو', 'ديبوجوي', 'إنديورا', 'إيفوكا', 'بالوت', 'TALYNTA', 'إكسديور', 'تالينتا', 'دوكسيندا', 'إنوجارا', 'ايلونج', 'إفوكا'], 'ssri', 'anyTime', 'none', 'قبل الحاجة بساعة إلى ثلاث ساعات مع كوب ماء كامل، وليس يومياً.', 'SSRI قصير المفعول؛ دوخة وإغماء محتمل، يُتجنب مع مضادات الاكتئاب الأخرى.'),
  entry('سيتاغليبتين/ميتفورمين', 'sitagliptin-metformin', ['جليبتاميت', 'gliptamet', 'جانوميت', 'janumet'], 'dpp4Inhibitor', 'withMeals', 'withFood', 'مع الوجبة مرتين يومياً.', 'يجمع DPP-4 مع ميتفورمين؛ يُوقف قبل الصبغة والعمليات، وتُراقَب الكلى.'),
  entry('بيوغليتازون/ميتفورمين', 'pioglitazone-metformin', ['جلادوس ميت', 'glados-met', 'glados met'], 'otherAntidiabetic', 'withMeals', 'withFood', 'مع الوجبة.', 'احتباس سوائل وتورم؛ يُتجنب مع قصور القلب.'),
  entry('أورليستات', 'orlistat', ['فاتلوس', 'fatlos', 'زينيكال', 'xenical', 'أورليستات', 'orlistat'], 'otherMedication', 'withMeals', 'withFood', 'مع كل وجبة فيها دهون، أو خلال ساعة بعدها.', 'يقلل امتصاص الفيتامينات الذائبة في الدهون؛ يُفصل عن الفيتامينات بساعتين.'),
  entry('لانسوبرازول', 'lansoprazole', ['بيبتازول', 'peptazole', 'لانزور', 'lanzor', 'لانسوبرازول', 'lansoprazole', 'زوتون', 'zoton', 'LANSOMID', 'لونزت', 'تاكيبرون', 'LANFAST'], 'protonPumpInhibitor', 'morning', 'beforeFood', 'قبل الإفطار بنصف ساعة.', 'يُفضّل أقصر مدة ممكنة لكبار السن؛ يقلل امتصاص ب١٢ والمغنيسيوم.'),
  entry('سيفاكلور', 'cefaclor', ['سيكلور', 'ceclor', 'سيكلور ام ار', 'ceclor mr', 'تابيكلور', 'tabiclor', 'سيفاكلور', 'cefaclor', 'سيكلور م.م', 'ميداسيف', 'بيوسف', 'FORTICEF', 'كلوراسيف فورت', 'كلوراسيف', 'CLORACEF', 'تابيكلور ام.ار'], 'cephalosporin', 'anyTime', 'none', 'أكمل المدة كاملة ولو تحسنت؛ الممتد المفعول مع الأكل.', 'سيفالوسبورين من الجيل الثاني؛ يُسأل عن حساسية البنسلين.'),
  entry('سيفادروكسيل', 'cefadroxil', ['روكسيل', 'roxil', 'دوريسيف', 'duricef', 'سيفادروكسيل', 'cefadroxil', 'بيودروكسيل', 'biodroxil', 'سيفادروكس', 'ميدروكسيل', 'روكسل'], 'cephalosporin', 'anyTime', 'none', 'أكمل المدة كاملة ولو تحسنت.', 'سيفالوسبورين من الجيل الأول؛ تُعدَّل مع الكلى.'),
  entry('سيفدينير', 'cefdinir', ['مينوسيت', 'minocet', 'أومنيسيف', 'omnicef', 'سيفدينير', 'cefdinir', 'DENACIF', 'أومنيسف', 'ديناسيف', 'سيفاركس', 'زيفانير', 'SEFARIX', 'مينوست', 'أزورد'], 'cephalosporin', 'anyTime', 'none', 'بعيداً عن الحديد ومضادات الحموضة بساعتين.', 'سيفالوسبورين من الجيل الثالث؛ قد يلوّن البراز بالأحمر مع الحديد.'),
  entry('سيفديتورين', 'cefditoren', ['مياكت', 'meiact', 'سيفديتورين', 'cefditoren'], 'cephalosporin', 'withMeals', 'withFood', 'مع الأكل ليُمتص جيداً.', 'سيفالوسبورين من الجيل الثالث؛ يُتجنب مع مضادات الحموضة وحاصرات H2.'),
  entry('جيميفلوكساسين', 'gemifloxacin', ['فلوكساج', 'floxag', 'فاكتيف', 'factive', 'جيميفلوكساسين', 'gemifloxacin'], 'fluoroquinolone', 'anyTime', 'none', 'بعيداً عن الحليب والكالسيوم والحديد بساعتين.', 'فلوروكينولون؛ خطر على الأوتار والقلب لدى كبار السن، وطفح جلدي شائع.'),
  entry('لينيزوليد', 'linezolid', ['كينزادو', 'kinzado', 'زيفوكس', 'zyvox', 'لينيزوليد', 'linezolid', 'ليدولينز', 'ليندك', 'زيليون', 'لينزال', 'Zersa', 'زودينيكس', 'زينكس', 'زيرسا', 'DILIZOLEN', 'زيكسترو', 'زليون'], 'otherAntibiotic', 'anyTime', 'none', 'كل ١٢ ساعة بانتظام، وتجنب الجبن المعتّق والمخللات.', 'يتفاعل مع مضادات الاكتئاب (متلازمة السيروتونين) وأطعمة التيرامين؛ تُراقَب الصفائح.'),
  entry('حمض الفوسيديك', 'fusidic acid', ['فيوسيدرم', 'fusiderm', 'زيتا', 'zeta', 'فيوسيدين', 'fucidin', 'فيوسيدرم ب', 'fusiderm b', 'زيتا كورت', 'zeta-cort', 'فوسيكورت', 'fucicort', 'بالاد', 'أوبتيفيوسين', 'فيوسيثالميك لزجة', 'فيوسيباكت', 'FUSIVER', 'FUTASOLE', 'ديرموفيوسين', 'يوسيديرم', 'جينستي'], 'otherAntibiotic', 'anyTime', 'none', 'طبقة رقيقة على الجلد المصاب مرتين إلى ثلاثاً يومياً.', 'موضعي؛ النوع المركّب مع الكورتيزون لا يُستخدم أكثر من أسبوعين.'),
  entry('كيتوكونازول', 'ketoconazole', ['فافو', 'vavo', 'نيزورال', 'nizoral', 'كيتوكونازول', 'ketoconazole', 'أفورال', 'كلارازول', 'دروف'], 'antifungal', 'anyTime', 'none', 'الشامبو أو الكريم موضعياً حسب الوصفة.', 'الاستخدام الموضعي آمن؛ الأقراص الفموية سامة للكبد ونادرة الاستخدام.'),
  entry('فوريكونازول', 'voriconazole', ['فولتيرا', 'vultera', 'فيفوناز', 'vfonaz', 'فيفند', 'vfend', 'فوريكونازول', 'voriconazole', 'فوريسيت', 'فیكانزول', 'فودار', 'فوريكونازول إم بي', 'VOLCON', 'فوكونزا', 'فوستيفاز'], 'antifungal', 'anyTime', 'emptyStomach', 'قبل الأكل بساعة أو بعده بساعة، كل ١٢ ساعة.', 'تداخلات كثيرة (ستاتين، وارفارين، مهدئات)؛ اضطراب الرؤية مؤقت.'),
  entry('إنتيكافير', 'entecavir', ['هيبافير', 'hepavir', 'هيباتاب', 'hepatab', 'باراكلود', 'baraclude', 'إنتيكافير', 'entecavir', 'ARVIDA', 'TECABEN', 'إتڤاب', 'إينتافير', 'كاڤيرا', 'ELIVE', 'أداكتير'], 'antiviral', 'bedtime', 'emptyStomach', 'على معدة فارغة: بعد الأكل بساعتين وقبله بساعتين، في وقت ثابت.', 'لالتهاب الكبد ب؛ لا يُوقف دون الطبيب وتُعدَّل الجرعة مع الكلى.'),
  entry('سوفوسبوفير', 'sofosbuvir', ['سوفيرا', 'sovira', 'سوفالدي', 'sovaldi', 'سوفوسبوفير', 'sofosbuvir', 'جراتزيانو', 'سوفوكيور'], 'antiviral', 'anyTime', 'none', 'في الوقت نفسه كل يوم، مع الأكل أو بدونه، ولا تفوّت جرعة.', 'لالتهاب الكبد ج؛ يُتجنب مع الأميودارون (بطء قلب شديد).'),
  entry('داكلاتاسفير', 'daclatasvir', ['ليفيرا', 'levera', 'داكلينزا', 'daklinza', 'داكلاتاسفير', 'daclatasvir'], 'antiviral', 'anyTime', 'none', 'في الوقت نفسه كل يوم مع السوفوسبوفير.', 'يُؤخذ مع سوفوسبوفير؛ تداخلات مع أدوية الصرع والريفامبيسين.'),
  entry('فالغانسيكلوفير', 'valganciclovir', ['فيركانزا', 'vercanza', 'فالسيت', 'valcyte', 'فالغانسيكلوفير', 'valganciclovir', 'فالجيفير', 'فالجاسيت', 'فالقان'], 'antiviral', 'withMeals', 'withFood', 'مع الأكل، ولا تكسر القرص.', 'لفيروس CMV بعد الزراعة؛ يثبّط نخاع العظم وتُراقَب الصورة الدموية.'),
  entry('إمتريسيتابين/تينوفوفير', 'emtricitabine-tenofovir', ['دانوفار', 'danovar', 'تروفادا', 'truvada'], 'antiviral', 'anyTime', 'none', 'قرص واحد يومياً في وقت ثابت.', 'تُراقَب الكلى والعظام؛ لا يُوقف فجأة لدى مرضى التهاب الكبد ب.'),
  entry('بيروكسيكام', 'piroxicam', ['فلدين', 'feldene', 'بيروكسيكام', 'piroxicam', 'بروكسيكام'], 'nsaid', 'withMeals', 'withFood', 'بعد الأكل مباشرة مرة واحدة يومياً.', 'مضاد التهاب طويل المفعول؛ خطر نزيف معدي عالٍ لدى كبار السن، يُتجنب مع مضادات التخثر.'),
  entry('لورنوكسيكام', 'lornoxicam', ['أوكسيرا', 'oxira', 'زينوريت', 'zenorit', 'zinoret', 'كسيفو', 'xefo', 'لورنوكسيكام', 'lornoxicam', 'إكسارا', 'ليروكسو', 'OXIRA RAPID', 'زيفو', 'Kalmo', 'کالمو', 'زيلورني'], 'nsaid', 'withMeals', 'withFood', 'بعد الأكل مباشرة، ولأقصر مدة.', 'مضاد التهاب؛ يُتجنب مع أمراض الكلى والقلب ومضادات التخثر.'),
  entry('سيكلوبنزابرين', 'cyclobenzaprine', ['بينزافليكس', 'benzaflex', 'بينزافليكس إكس آر', 'benzaflex xr', 'برولاكس', 'prolax', 'سيكلوبنزابرين', 'cyclobenzaprine', 'برولاكس ار'], 'anticholinergic', 'bedtime', 'none', 'قبل النوم لأنه يسبب النعاس، ولأيام قليلة فقط.', 'مرخٍ عضلي ثلاثي البنية؛ نعاس وجفاف فم وإمساك، غير مناسب لكبار السن ومرضى الخرف.'),
  entry('إليتريبتان', 'eletriptan', ['ميجروتان', 'migrotan', 'ريلباكس', 'relpax', 'إليتريبتان', 'eletriptan', 'إليبتان', 'إليتريفاز'], 'triptan', 'anyTime', 'none', 'عند بدء نوبة الشقيقة، وتُكرر بعد ساعتين إن لزم.', 'يُتجنب مع أمراض القلب والضغط غير المنضبط؛ لا يُجمع مع تريبتان آخر خلال ٢٤ ساعة.'),
  entry('أوكسكاربازيبين', 'oxcarbazepine', ['كاربازيو', 'carpazio', 'تريليبتال', 'trileptal', 'أوكسكاربازيبين', 'oxcarbazepine', 'ترايلبتال'], 'anticonvulsant', 'anyTime', 'none', 'مرتين يومياً في وقتين ثابتين، مع الأكل أو بدونه.', 'يخفض الصوديوم خصوصاً لدى كبار السن؛ يُراقَب بالتحليل، ولا يُوقف فجأة.'),
  entry('لاكوساميد', 'lacosamide', ['لوسام', 'lusam', 'لازور', 'lazure', 'فيمبات', 'vimpat', 'لاكوساميد', 'lacosamide', 'لوسابیل', 'لاكوساميد ال اتش', 'لاكوساميد جينيفارم', 'Trepadio', 'لوكوفاب', 'كوساجين', 'لاكوساميد الراي', 'لوميبات', 'بارنسو', 'بارانسو', 'لاكوساميد كو'], 'anticonvulsant', 'anyTime', 'none', 'مرتين يومياً في وقتين ثابتين، ولا تتوقف فجأة.', 'يُراقَب تخطيط القلب لدى مرضى اضطراب التوصيل؛ دوخة وازدواج رؤية.'),
  entry('إيسزوبيكلون', 'eszopiclone', ['زونام', 'zonam', 'لونيستا', 'lunesta', 'إيسزوبيكلون', 'eszopiclone'], 'zDrug', 'bedtime', 'beforeSleep', 'قبل النوم مباشرة، ولا تأخذها إلا إن كان أمامك ٧ ساعات نوم.', 'منوّم؛ يزيد خطر السقوط والتشوش لدى كبار السن، ولأقصر مدة ممكنة.'),
  entry('باليبيريدون', 'paliperidone', ['باليبرا', 'palipra', 'إنفيغا', 'invega', 'باليبيريدون', 'paliperidone', 'إنفيجا'], 'antipsychotic', 'morning', 'none', 'صباحاً مع كوب ماء، ولا تكسر القرص الممتد.', 'مضاد ذهان؛ تُراقَب الحركة اللاإرادية والوزن والبرولاكتين.'),
  entry('لوراسيدون', 'lurasidone', ['ديبيلور', 'debilur', 'لاتودا', 'latuda', 'لوراسيدون', 'lurasidone', 'Laroza', 'إلبالوران', 'إيلورا', 'نوفس'], 'antipsychotic', 'evening', 'withFood', 'مع وجبة لا تقل عن ٣٥٠ سعرة ليُمتص جيداً.', 'مضاد ذهان؛ تملل وأرق ونعاس، يُراقَب السكر والدهون.'),
  entry('بريكسبيبرازول', 'brexpiprazole', ['ديبريكس', 'debrex', 'ريكسولتي', 'rexulti', 'بريكسبيبرازول', 'brexpiprazole', 'زولابري', 'ريكزولتي'], 'antipsychotic', 'anyTime', 'none', 'مرة واحدة يومياً في وقت ثابت.', 'مضاد ذهان؛ تملل وزيادة وزن، ويُراقَب السكر.'),
  entry('ميثيل فينيدات', 'methylphenidate', ['كويليفانت', 'quillivant', 'ريتالين', 'ritalin', 'كونسيرتا', 'concerta', 'ميثيل فينيدات', 'methylphenidate', 'كونسنتيا'], 'otherMedication', 'morning', 'withFood', 'صباحاً مع الإفطار؛ لا تأخذها بعد الظهر حتى لا تؤرقك.', 'منبّه لفرط الحركة؛ يرفع الضغط والنبض ويقلل الشهية، ويُتجنب مع مثبطات MAO.'),
  entry('ميثيل بريدنيزولون', 'methylprednisolone', ['إنتيدرول', 'intidrol', 'ميدرول', 'medrol', 'سولوميدرول', 'solu-medrol', 'ميثيل بريدنيزولون', 'methylprednisolone'], 'corticosteroid', 'morning', 'withFood', 'الجرعة كاملة صباحاً مع الإفطار.', 'كورتيزون؛ يرفع السكر والضغط، ولا يُوقف فجأة بعد أسبوعين.'),
  entry('بيتاميثازون', 'betamethasone', ['تابيتا', 'tabeta', 'بيتنوفيت', 'betnovate', 'روليب', 'rolip', 'بيتاميثازون', 'betamethasone', 'ديبروساليك', 'diprosalic', 'بتنوفيت', 'BETASONE'], 'corticosteroid', 'anyTime', 'none', 'طبقة رقيقة موضعياً مرة أو مرتين يومياً، ولأقصر مدة.', 'كورتيزون موضعي قوي؛ ترقق الجلد مع الاستخدام الطويل، ويُتجنب على الوجه.'),
  entry('سيناكالسيت', 'cinacalcet', ['جلاندي', 'glandy', 'إندوليت', 'endolet', 'ميمبارا', 'mimpara', 'سيناكالسيت', 'cinacalcet', 'Cincet', 'سيناك', 'لاناسيت'], 'otherMedication', 'withMeals', 'withFood', 'مع الأكل أو بعده مباشرة.', 'لفرط جارات الدرقية لدى مرضى الغسيل؛ يخفض الكالسيوم وتُراقَب التحاليل.'),
  entry('سيفيلامير', 'sevelamer', ['رينومير', 'renomer', 'رينفيلا', 'renvela', 'سيفيلامير', 'sevelamer', 'سيلاڨاس', 'لامسيف', 'RENAPAT', 'رنليما'], 'otherMedication', 'withMeals', 'withFood', 'مع كل وجبة، ولا تكسر القرص.', 'رابط فوسفات لمرضى الكلى؛ يُفصل عن الأدوية الأخرى بساعة قبل أو ٣ ساعات بعد.'),
  entry('ديفيراسيروكس', 'deferasirox', ['زوفاكس', 'xofax', 'إكسجاد', 'exjade', 'جادينو', 'jadenu', 'ديفيراسيروكس', 'deferasirox', 'إكسجيد', 'IROREST FCT', 'فيروليبر', 'ديفيروكس', 'ديكسروفكس', 'لوفرين', 'توكسيفرو', 'ديفيراجوب', 'جادنيو', 'فرماتا', 'آيرورست', 'سيكفريكس', 'فيراسيرو'], 'otherMedication', 'morning', 'emptyStomach', 'مرة يومياً قبل الأكل بنصف ساعة، في وقت ثابت.', 'خالب للحديد لمرضى الثلاسيميا؛ تُراقَب الكلى والكبد والسمع والبصر.'),
  entry('حمض الزوليدرونيك', 'zoledronic acid', ['أوستاديل', 'ostadil', 'أكلاستا', 'aclasta', 'زوميتا', 'zometa', 'زوليدرونيك', 'zoledronic', 'زولیدرونیك اس بي', 'زوليدرا', 'أسيدوكساكس', 'زودريك', 'زولدرون'], 'bisphosphonate', 'anyTime', 'none', 'حقنة وريدية في المستشفى مرة سنوياً؛ اشرب ماءً كافياً قبلها.', 'أعراض شبيهة بالإنفلونزا بعد الجرعة الأولى؛ يحتاج فيتامين د وكالسيوم كافيين، وفحص الأسنان قبله.'),
  entry('تيريباراتيد', 'teriparatide', ['تيروسا', 'terrosa', 'فورتيو', 'forteo', 'تيريباراتيد', 'teriparatide', 'سوندلباي', 'اوسنديا', 'بونتيو'], 'otherMedication', 'bedtime', 'none', 'حقنة تحت الجلد يومياً، ويُفضّل مساءً بعد الجلوس.', 'لهشاشة العظام الشديدة؛ دوخة بعد الحقن أول أيام، ومدة العلاج سنتان كحد أقصى.'),
  entry('تاكروليموس', 'tacrolimus', ['كروتال', 'crotal', 'بروغراف', 'prograf', 'أدفاغراف', 'advagraf', 'تاكروليموس', 'tacrolimus', 'روليتاك اكس ال', 'ARNALTEM', 'تاكومس', 'رولتاك', 'روليتاك'], 'immunosuppressant', 'anyTime', 'emptyStomach', 'في الوقت نفسه كل ١٢ ساعة، وبالطريقة نفسها مع الأكل دائماً، وتجنب الجريب فروت.', 'بعد الزراعة؛ يُراقَب مستواه بالدم، وتداخلات كثيرة مع المضادات الحيوية ومضادات الفطريات.'),
  entry('ميكوفينولات', 'mycophenolate', ['سيللونا', 'cellona', 'سيلسبت', 'cellcept', 'مايفورتيك', 'myfortic', 'ميكوفينولات', 'mycophenolate', 'لاموكون', 'سيلسيبت', 'أكسبت', 'ميكوفينوليت موفيتيل ماركان', 'سیلونا', 'مايورا', 'موفيتاب', 'مايفورتي', 'ميكوفينوليك أسيد بيوكون', 'موفيكون دي ار', 'ميكوفينوليت موفيتيل', 'ميكوفينولات الصوديوم', 'ميكوفينولات صوديوم امكيور'], 'immunosuppressant', 'anyTime', 'emptyStomach', 'على معدة فارغة كل ١٢ ساعة، ولا تفتح الكبسولة.', 'بعد الزراعة؛ يثبّط المناعة وتُراقَب الصورة الدموية، ويُفصل عن مضادات الحموضة.'),
  entry('فينغوليمود', 'fingolimod', ['جوليمارا', 'golimara', 'جيلينيا', 'gilenya', 'فينغوليمود', 'fingolimod', 'فينرينا', 'أڤینورا', 'سفينقولن', 'Eligon', 'أوليما', 'فيجونا', 'جوليفا', 'فيجويا', 'Keroz', 'جيموريا'], 'immunosuppressant', 'anyTime', 'none', 'مرة يومياً في وقت ثابت، ولا تتوقف دون الطبيب.', 'للتصلب المتعدد؛ بطء قلب بعد الجرعة الأولى (مراقبة ٦ ساعات)، وتُراقَب العدوى.'),
  entry('إيماتينيب', 'imatinib', ['إيميوتين', 'imutin', 'جليفيك', 'glivec', 'gleevec', 'إيماتينيب', 'imatinib', 'زامينيب', 'ايماتنيب كو', 'Tyronib', 'إيمالار', 'إیموتین', 'كيتوفا', 'مافيك', 'سيميفيل'], 'otherMedication', 'withMeals', 'withFood', 'مع وجبة وكوب ماء كبير.', 'علاج موجّه لسرطان الدم؛ احتباس سوائل وتورم، وتداخلات مع الستاتين والوارفارين.'),
  entry('ليتروزول', 'letrozole', ['روزليت', 'rozlet', 'فيمارا', 'femara', 'ليتروزول', 'letrozole', 'ليتارا', 'فيمابلكس', 'فيماار', 'TREZOL', 'زورولا'], 'otherMedication', 'anyTime', 'none', 'قرص واحد يومياً في وقت ثابت.', 'مثبط أروماتاز لسرطان الثدي؛ هشاشة عظام وآلام مفاصل، يحتاج فيتامين د وكالسيوم.'),
  entry('إكزيمستان', 'exemestane', ['إيزولوك', 'ezoloc', 'أروماسين', 'aromasin', 'إكزيمستان', 'exemestane', 'زيميتان', 'أريكسا', 'أرومابلكس'], 'otherMedication', 'withMeals', 'withFood', 'بعد الأكل مرة يومياً.', 'مثبط أروماتاز لسرطان الثدي؛ هشاشة عظام وهبّات ساخنة.'),
  entry('كابسيتابين', 'capecitabine', ['كاتابينا', 'catabina', 'زيلودا', 'xeloda', 'كابسيتابين', 'capecitabine', 'كابيسيتابين بي', 'بيتاكرو', 'أسيدا', 'كسيلودا', 'Emcap', 'ديروجت', 'كابسيتابين نيابوليس', 'اكسيلوباين'], 'otherMedication', 'withMeals', 'withFood', 'خلال نصف ساعة بعد الوجبة، مرتين يومياً.', 'كيماوي فموي؛ إسهال ومتلازمة اليد والقدم، وتداخل خطر مع الوارفارين.'),
  entry('أبيراتيرون', 'abiraterone', ['تيجارون', 'tigaron', 'زايتيجا', 'زيطيبا', 'zytiga', 'أبيراتيرون', 'abiraterone', 'فيلوماكستو', 'ابيتايل', 'ABREMIA', 'إيراتين', 'ابروتين', 'أبيراتيرون اسيتات نيابوليس', 'ابوديكس', 'أبيراتيرون اس بي', 'ستاماجين'], 'otherMedication', 'morning', 'emptyStomach', 'على معدة فارغة: قبل الأكل بساعة أو بعده بساعتين.', 'لسرطان البروستاتا مع بريدنيزون؛ يرفع الضغط ويخفض البوتاسيوم، وتُراقَب الكبد.'),
  entry('سونيتينيب', 'sunitinib', ['ريموستا', 'remosta', 'سوتنت', 'sutent', 'سونيتينيب', 'sunitinib', 'SUTEXA', 'سنتينيب فارماكير', 'رينوليب', 'رينيس', 'سوتكسب'], 'otherMedication', 'anyTime', 'none', 'مرة يومياً في وقت ثابت، مع الأكل أو بدونه.', 'علاج موجّه للكلى والجهاز الهضمي؛ يرفع الضغط ويؤثر على الغدة الدرقية والقلب.'),
  entry('تيموزولوميد', 'temozolomide', ['لاجونا', 'lagona', 'تيمودال', 'temodal', 'تيموزولوميد', 'temozolomide', 'زولوميد', 'تيجوزول'], 'otherMedication', 'bedtime', 'emptyStomach', 'على معدة فارغة قبل النوم مع كوب ماء، ولا تفتح الكبسولة.', 'كيماوي لأورام الدماغ؛ غثيان (يُعطى مضاد غثيان قبله) وتثبيط نخاع العظم.'),
  entry('روفلوميلاست', 'roflumilast', ['روفلاست', 'roflast', 'دالريسب', 'daxas', 'daliresp', 'روفلوميلاست', 'roflumilast'], 'bronchodilator', 'anyTime', 'none', 'قرص واحد يومياً في وقت ثابت.', 'للانسداد الرئوي المزمن؛ نقص وزن وإسهال وتقلب مزاج، يُتجنب مع الاكتئاب.'),
  entry('مستخلص اللبلاب', 'ivy leaf extract', ['إيزيبان', 'ezipan', 'بروسبان', 'prospan', 'لبلاب', 'ivy', 'هيديرا', 'hedera'], 'otherMedication', 'anyTime', 'none', 'ملعقة شراب مرتين إلى ثلاثاً يومياً للسعال.', 'عشبي للبلغم؛ آمن، ويُؤخذ بعيداً عن مثبطات السعال.'),
  entry('ديسلوراتادين/سودوإيفيدرين', 'desloratadine-pseudoephedrine', ['لورينيز دي', 'lorinase d', 'إيريوس دي', 'aerius d', 'كلارينيز دي'], 'decongestant', 'morning', 'none', 'صباحاً؛ قد يسبب أرقاً إن أُخذ مساءً.', 'مزيل احتقان مع مضاد هيستامين؛ يرفع الضغط والنبض، يُتجنب مع الضغط والقلب والبروستاتا.'),
  // أدوية الأورام وأمراض الدم (قائمة سدير للأدوية): معظمها يُعطى في المستشفى، وتُسجَّل في التطبيق لمتابعة المواعيد والأعراض.
  entry('دوسيتاكسيل', 'docetaxel', ['تاكسوتير', 'taxotere', 'دوسيتاكسيل', 'docetaxel', 'دوسيتاكسل'], 'otherMedication', 'anyTime', 'none', 'جلسة كيماوي بالوريد في المستشفى؛ سجّل موعدها واشرب ماءً كافياً قبلها.', 'كيماوي وريدي؛ يثبّط نخاع العظم، ويُراقَب احتباس السوائل والأعصاب الطرفية، ويُعطى كورتيزون قبله.'),
  entry('ليناليدوميد', 'lenalidomide', ['ريفليميد', 'ريڤليميد', 'revlimid', 'ليناليدوميد', 'lenalidomide'], 'immunosuppressant', 'anyTime', 'none', 'كبسولة يومياً في وقت ثابت حسب دورة العلاج، ولا تفتحها.', 'لعلاج الورم النقوي؛ خطر جلطات (يُعطى معه أسبرين أو مضاد تخثر)، وتُراقَب الصورة الدموية أسبوعياً في البداية.'),
  entry('بورتيزوميب', 'bortezomib', ['فيلكيد', 'velcade', 'ڤالتروزا', 'valtroza', 'بورتيزوميب', 'بورتزوميب', 'bortezomib'], 'otherMedication', 'anyTime', 'none', 'حقنة في المستشفى حسب الجدول؛ أخبر الطبيب عن أي تنميل أو خدر.', 'لعلاج الورم النقوي؛ اعتلال أعصاب طرفية وهبوط ضغط عند الوقوف، ويُراقَب السكر والصفائح.'),
  entry('أزاسيتيدين', 'azacitidine', ['فيزيدا', 'vidaza', 'أزاسيتيدين', 'azacitidine'], 'otherMedication', 'anyTime', 'none', 'حقنة تحت الجلد في المستشفى لسبعة أيام كل دورة.', 'لمتلازمة خلل التنسج النقوي؛ غثيان وتثبيط نخاع العظم، ويُراقَب موضع الحقن.'),
  entry('بيميتريكسيد', 'pemetrexed', ['أليمترا', 'alimta', 'بيميتريكسيد', 'pemetrexed'], 'otherMedication', 'anyTime', 'none', 'جلسة بالوريد في المستشفى؛ لا تنسَ حمض الفوليك وفيتامين ب١٢ قبلها كما وصف الطبيب.', 'كيماوي وريدي؛ يلزم حمض الفوليك وب١٢ مسبقاً، ويُتجنب مضاد الالتهاب قبله وبعده، وتُراقَب الكلى.'),
  entry('داساتينيب', 'dasatinib', ['سبرايسيل', 'sprycel', 'داساتينيب', 'dasatinib'], 'otherMedication', 'anyTime', 'none', 'قرص واحد يومياً في وقت ثابت، مع الأكل أو بدونه، ولا تكسره.', 'علاج موجّه لسرطان الدم؛ احتباس سوائل حول الرئة ونزيف، ويُفصل عن مثبطات الحموضة بساعتين.'),
  entry('يوديد البوتاسيوم', 'potassium iodide', ['تيرودا', 'teroda', 'يوديد البوتاسيوم', 'potassium iodide', 'ki'], 'antithyroid', 'withMeals', 'withFood', 'مع الأكل والماء لتخفيف تهيج المعدة، وبتعليمات الطبيب فقط.', 'لحماية الغدة من اليود المشع أو قبل جراحة الدرقية؛ لا يُستخدم مع فرط الحساسية لليود.'),
];
