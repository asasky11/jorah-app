import * as Crypto from 'expo-crypto';

/**
 * نماذج البيانات بنفس صيغة JSON التي يكتبها تطبيق iOS في `users/{uid}/data/snapshot`.
 *
 * مهم: اللقطة تحمل حقولاً لا يعرفها تطبيق أندرويد (الشركاء، النطاق الآمن، الإعدادات، المرفقات…).
 * لذلك كل كائن يحتفظ بحقوله الأصلية (`[key: string]: unknown`) ونعدّل الحقول المعروفة فقط بالدمج
 * (`{...item, status}`)، حتى لا يُمسح شيء يحتاجه تطبيق iOS.
 */

export type ReminderType = 'medication' | 'appointment';
export type DoseStatus = 'pending' | 'taken' | 'skipped';

export interface ReminderItem {
  id: string;
  title: string;
  detail: string;
  /** تاريخ ISO 8601 بدون أجزاء الثانية (صيغة JSONEncoder.iso8601 في Swift). */
  time: string;
  type: ReminderType;
  status: DoseStatus;
  isCritical: boolean;
  snoozeCount: number;
  completedAt?: string;
  location?: string;
  notes?: string;
  [key: string]: unknown;
}

export type PillShape = 'round' | 'oval' | 'tablet' | 'capsule';
export type PillColor = 'white' | 'yellow' | 'blue' | 'red' | 'green' | 'orange' | 'pink';
export type IntakeInstruction = 'none' | 'withFood' | 'beforeFood' | 'emptyStomach' | 'beforeSleep';

export interface MedicationInfo {
  name: string;
  dosage: string;
  shape: PillShape;
  color: PillColor;
  instruction: IntakeInstruction;
  packageSize: number;
  remainingCount: number;
  lowStockThreshold: number;
  isCritical: boolean;
  [key: string]: unknown;
}

export type AgeGroup = 'under18' | 'from18To39' | 'from40To59' | 'over60';
export type ChronicCondition =
  | 'diabetes' | 'hypertension' | 'heart' | 'asthma' | 'kidney' | 'thyroid' | 'cholesterol' | 'alzheimer';

export interface MedicalProfile {
  name: string;
  ageGroup: AgeGroup;
  conditions: ChronicCondition[];
  healthNotes?: string;
  isAlzheimerModeEnabled?: boolean;
  caregiverPhone?: string;
  /** صورة مصغّرة بترميز Base64 (Data في Swift). */
  photoData?: string;
  [key: string]: unknown;
}

/** اللقطة الكاملة؛ الحقول الأخرى (caregivers, safeZone, settings) تُمرَّر كما هي. */
export interface Snapshot {
  updatedAt: string;
  profile?: MedicalProfile | null;
  medications: MedicationInfo[];
  items: ReminderItem[];
  caregivers: unknown[];
  [key: string]: unknown;
}

export const emptySnapshot = (): Snapshot => ({
  updatedAt: isoDate(new Date(0)),
  profile: null,
  medications: [],
  items: [],
  caregivers: [],
});

/** نفس صيغة JSONEncoder.iso8601 في Swift (بلا أجزاء الثانية)؛ إصدارات iOS الأقدم ترفض أجزاء الثانية فتفشل قراءة اللقطة كلها. */
export function isoDate(date: Date): string {
  return date.toISOString().replace(/\.\d{3}Z$/, 'Z');
}

/** معرّف UUID بأحرف كبيرة كما يرمّزه Swift. */
export function newID(): string {
  return Crypto.randomUUID().toUpperCase();
}

// MARK: - العناوين العربية

export const ageGroupTitles: Record<AgeGroup, string> = {
  under18: 'أقل من ١٨ سنة',
  from18To39: '١٨ – ٣٩ سنة',
  from40To59: '٤٠ – ٥٩ سنة',
  over60: '٦٠ سنة فأكثر',
};

export const conditionTitles: Record<ChronicCondition, string> = {
  diabetes: 'السكري',
  hypertension: 'ضغط الدم',
  heart: 'القلب',
  asthma: 'الربو',
  kidney: 'الكلى',
  thyroid: 'الغدة الدرقية',
  cholesterol: 'الكوليسترول',
  alzheimer: 'الزهايمر',
};

export const instructionTitles: Record<IntakeInstruction, string> = {
  none: 'بدون تعليمات',
  withFood: 'مع الأكل',
  beforeFood: 'قبل الأكل',
  emptyStomach: 'على الريق',
  beforeSleep: 'قبل النوم',
};

export const shapeTitles: Record<PillShape, string> = {
  round: 'دائرية',
  oval: 'بيضاوية',
  tablet: 'قرص',
  capsule: 'كبسولة',
};

export const colorTitles: Record<PillColor, string> = {
  white: 'أبيض',
  yellow: 'أصفر',
  blue: 'أزرق',
  red: 'أحمر',
  green: 'أخضر',
  orange: 'برتقالي',
  pink: 'وردي',
};

// MARK: - الجدولة (مطابقة لـ RepeatRule.medicationOccurrences في iOS)

export type RepeatRule = { kind: 'once' } | { kind: 'daily' } | { kind: 'weekdays'; weekdays: number[] };

/** الأيام بترقيم Calendar في Swift: الأحد = 1 … السبت = 7. */
const swiftWeekday = (date: Date) => date.getDay() + 1;

export function medicationOccurrences(params: {
  title: string;
  detail: string;
  /** أوقات اليوم بالدقائق من منتصف الليل. */
  times: number[];
  rule: RepeatRule;
  isCritical: boolean;
  horizonDays?: number;
  now?: Date;
}): ReminderItem[] {
  const { title, detail, rule, isCritical, horizonDays = 14, now = new Date() } = params;
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const offsets: number[] = [];
  for (let offset = 0; offset < (rule.kind === 'once' ? 1 : horizonDays); offset++) {
    const day = new Date(today);
    day.setDate(today.getDate() + offset);
    if (rule.kind === 'weekdays' && !rule.weekdays.includes(swiftWeekday(day))) continue;
    offsets.push(offset);
  }
  const times = [...params.times].sort((a, b) => a - b);
  const items: ReminderItem[] = [];
  for (const offset of offsets) {
    for (const minutes of times) {
      const time = new Date(today);
      time.setDate(today.getDate() + offset);
      time.setHours(Math.floor(minutes / 60), minutes % 60, 0, 0);
      items.push({
        id: newID(),
        title,
        detail,
        time: isoDate(time),
        type: 'medication',
        status: 'pending',
        isCritical,
        snoozeCount: 0,
      });
    }
  }
  return items;
}

/** أوقات افتراضية موزعة على اليوم بحسب عدد المرات (كما في iOS). */
export function defaultTimes(count: number): number[] {
  switch (count) {
    case 1: return [8 * 60];
    case 2: return [8 * 60, 20 * 60];
    case 3: return [8 * 60, 14 * 60, 20 * 60];
    default: return [8 * 60, 12 * 60, 16 * 60, 21 * 60];
  }
}

// MARK: - مساعدات العرض

export const isSameDay = (a: Date, b: Date) =>
  a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();

export function formatTime(date: Date): string {
  return date.toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' });
}

export function minutesLabel(minutes: number): string {
  const d = new Date();
  d.setHours(Math.floor(minutes / 60), minutes % 60, 0, 0);
  return formatTime(d);
}

export type DayPeriod = 'morning' | 'afternoon' | 'evening' | 'night';

export function dayPeriod(date: Date): DayPeriod {
  const h = date.getHours();
  if (h >= 5 && h < 12) return 'morning';
  if (h >= 12 && h < 17) return 'afternoon';
  if (h >= 17 && h < 21) return 'evening';
  return 'night';
}

export const periodTitles: Record<DayPeriod, string> = {
  morning: 'الصباح',
  afternoon: 'الظهيرة',
  evening: 'المساء',
  night: 'الليل',
};
