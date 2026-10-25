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

/**
 * سبب تخطّي الجرعة (ReminderItem.SkipReason في iOS). يُحفظ مع `status: 'skipped'` حتى تبقى الحالة نفسها
 * مفهومة للإصدارات الأقدم من التطبيقين، ويُميّز العرض بين «تخطّيتها» و«نفد المخزون» و«أوقفه الطبيب».
 */
export type SkipReason = 'forgot' | 'sideEffects' | 'notNeeded' | 'outOfStock' | 'stoppedByDoctor' | 'other';

export const skipReasonTitles: Record<SkipReason, string> = {
  forgot: 'نسيت',
  sideEffects: 'أعراض جانبية',
  notNeeded: 'لم أحتج إليها',
  outOfStock: 'نفد المخزون',
  stoppedByDoctor: 'أوقفه الطبيب',
  other: 'سبب آخر',
};

/** أسباب التخطّي التي يختارها المريض بنفسه في ورقة الإجراءات (الباقي تُسجَّل من إجراءات مخصصة). */
export const patientSkipReasons: SkipReason[] = ['forgot', 'sideEffects', 'notNeeded', 'other'];

/** سبب إنهاء العلاج (MedicationInfo.CourseEndReason في iOS). */
export type CourseEndReason = 'finished' | 'stoppedByDoctor' | 'outOfStock';

export const courseEndTitles: Record<CourseEndReason, string> = {
  finished: 'انتهى العلاج',
  stoppedByDoctor: 'أوقفه الطبيب',
  outOfStock: 'نفد المخزون',
};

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
  /** سبب التخطّي عند `status === 'skipped'`؛ غيابه يعني تخطّياً عادياً. */
  skipReason?: SkipReason | null;
  location?: string;
  notes?: string;
  /** المدة التي يُرسل قبلها تنبيه مسبق للموعد (بالثواني). */
  reminderLeadTime?: number;
  /** الملف الطبي (المستشفى ورقم الملف) المرتبط بهذا الموعد. */
  hospitalRecordID?: string;
  [key: string]: unknown;
}

/** مرفق طبي (صورة أو PDF) يُحفظ محلياً فقط على الجهاز كما في iOS؛ لا يُرفع إلى السحاب. */
export interface Attachment {
  id: string;
  kind: 'image' | 'pdf';
  title: string;
  /** مسار الملف المحلي داخل مجلد التطبيق. */
  uri: string;
  createdAt: string;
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
  /** لحظة إعلان «انتهى العلاج» (ISO 8601، MedicationInfo.courseEndedAt في iOS)؛ غيابها يعني دواءً جارياً. */
  courseEndedAt?: string | null;
  /** لماذا انتهى العلاج: أكمله المريض، أوقفه الطبيب، أو نفد المخزون. غيابه مع `courseEndedAt` يعني «انتهى العلاج». */
  courseEndReason?: CourseEndReason | null;
  /** ملاحظة المريض عند الإيقاف (مثل اسم الطبيب أو سبب القرار)؛ تبقى في سجل الدواء. */
  courseEndNote?: string | null;
  [key: string]: unknown;
}

export type AgeGroup = 'under18' | 'from18To39' | 'from40To59' | 'over60';
export type ChronicCondition =
  | 'diabetes' | 'hypertension' | 'heart' | 'asthma' | 'kidney' | 'thyroid' | 'cholesterol' | 'alzheimer';

export type BloodType = 'A+' | 'A-' | 'B+' | 'B-' | 'AB+' | 'AB-' | 'O+' | 'O-';
export const bloodTypes: BloodType[] = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

/** أوقات الاستيقاظ والوجبات والنوم بالدقائق من منتصف الليل (ScheduleAdvisor.DailyRoutine في iOS). */
export interface DailyRoutine {
  wakeMinutes: number;
  breakfastMinutes: number;
  lunchMinutes: number;
  dinnerMinutes: number;
  bedtimeMinutes: number;
}

export const standardRoutine: DailyRoutine = {
  wakeMinutes: 7 * 60,
  breakfastMinutes: 8 * 60,
  lunchMinutes: 13 * 60 + 30,
  dinnerMinutes: 19 * 60 + 30,
  bedtimeMinutes: 22 * 60 + 30,
};

/** ملف طبي مسجّل لدى مستشفى: اسم الجهة ورقم الملف. */
export interface HospitalRecord {
  id: string;
  hospitalName: string;
  fileNumber: string;
  notes: string;
}

export function hospitalRecordSummary(record: HospitalRecord): string {
  const name = record.hospitalName.trim();
  const number = record.fileNumber.trim();
  if (name && number) return `${name} • رقم الملف ${number}`;
  if (name) return name;
  if (number) return `رقم الملف ${number}`;
  return '';
}

export interface MedicalProfile {
  name: string;
  ageGroup: AgeGroup;
  conditions: ChronicCondition[];
  healthNotes?: string;
  isAlzheimerModeEnabled?: boolean;
  caregiverPhone?: string;
  prefersLightInterface?: boolean;
  /** صورة مصغّرة بترميز Base64 (Data في Swift). */
  photoData?: string;
  routine?: DailyRoutine;
  healthClusterID?: string | null;
  bloodType?: BloodType | null;
  /** تاريخ الميلاد ISO 8601. */
  birthDate?: string | null;
  hospitalRecords?: HospitalRecord[];
  isDemoData?: boolean;
  [key: string]: unknown;
}

export function ageYears(profile: MedicalProfile | null | undefined, now = new Date()): number | null {
  if (!profile?.birthDate) return null;
  const birth = new Date(profile.birthDate);
  let years = now.getFullYear() - birth.getFullYear();
  const beforeBirthday = now.getMonth() < birth.getMonth() || (now.getMonth() === birth.getMonth() && now.getDate() < birth.getDate());
  if (beforeBirthday) years -= 1;
  return years;
}

export function ageGroupForAge(age: number): AgeGroup {
  if (age < 18) return 'under18';
  if (age < 40) return 'from18To39';
  if (age < 60) return 'from40To59';
  return 'over60';
}

// MARK: - شركاء الرعاية (Caregiver.swift)

export type CaregiverRelation = 'parent' | 'son' | 'daughter' | 'spouse' | 'brother' | 'sister' | 'professional' | 'relative';
export type CaregiverRole = 'viewOnly' | 'editor';
export type CaregiverStatus = 'pending' | 'active';

export interface CaregiverNotifications {
  doseTaken: boolean;
  doseLate: boolean;
  appointments: boolean;
  safeZoneExit: boolean;
}

export const defaultCaregiverNotifications = (): CaregiverNotifications => ({
  doseTaken: false,
  doseLate: true,
  appointments: true,
  safeZoneExit: true,
});

export interface Caregiver {
  id: string;
  name: string;
  relation: CaregiverRelation;
  phone: string;
  role: CaregiverRole;
  notifications: CaregiverNotifications;
  status: CaregiverStatus;
  addedAt: string;
  followerUID?: string | null;
  [key: string]: unknown;
}

export const relationTitles: Record<CaregiverRelation, string> = {
  parent: 'أب / أم',
  son: 'ابن',
  daughter: 'ابنة',
  spouse: 'زوج / زوجة',
  brother: 'أخ',
  sister: 'أخت',
  relative: 'أخرى',
  professional: 'مقدم رعاية طبي',
};

export const roleTitles: Record<CaregiverRole, string> = {
  viewOnly: 'متابعة فقط',
  editor: 'مشاركة موسعة (قيد التطوير)',
};

export const roleShortTitles: Record<CaregiverRole, string> = {
  viewOnly: 'متابعة',
  editor: 'تعديل',
};

// MARK: - النطاق الآمن (SafeZoneMonitor.swift)

export interface GeoPoint {
  latitude: number;
  longitude: number;
}

export interface SafeZone {
  center: GeoPoint;
  radius: number;
  isEnabled: boolean;
}

/** هامش الخروج: نصف القطر زائد خمسين متراً. */
export const SAFE_ZONE_EXIT_MARGIN = 50;

export interface ZoneEvent {
  id: string;
  date: string;
  kind: 'exit' | 'returned';
  point: GeoPoint;
  wasCaregiverNotified: boolean;
}

/** المسافة بالأمتار بين نقطتين (هافرسين). */
export function distanceMeters(a: GeoPoint, b: GeoPoint): number {
  const R = 6371000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(b.latitude - a.latitude);
  const dLon = toRad(b.longitude - a.longitude);
  const lat1 = toRad(a.latitude);
  const lat2 = toRad(b.latitude);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.min(1, Math.sqrt(h)));
}

export function mapsLink(point: GeoPoint, label = 'موقع المريض'): string {
  return `https://maps.google.com/?q=${point.latitude},${point.longitude}(${encodeURIComponent(label)})`;
}

// MARK: - الإعدادات (SettingsModel.swift)

export type AppAppearance = 'system' | 'dark' | 'light';
export type NotificationTone = 'system' | 'gentleBell' | 'waterDrops' | 'softChime' | 'familiarVoice';

export interface AppSettings {
  appearance: AppAppearance;
  medicationNotifications: boolean;
  appointmentNotifications: boolean;
  refillReminders: boolean;
  timeSensitiveAlerts: boolean;
  tone: NotificationTone;
  appleCalendarSync: boolean;
  googleCalendarSync: boolean;
  autoSync: boolean;
  travelTimeZoneAlerts: boolean;
  appLockWithBiometrics: boolean;
  shareAnonymousAnalytics: boolean;
  iCloudBackup: boolean;
  homeAddress: string;
  assistantNotifications: boolean;
  shareLocationWithCaregivers: boolean;
  awarenessCampaigns: boolean;
  shareHealthWithCaregivers: boolean;
  waterReminders: boolean;
  waterIntervalHours: number;
  [key: string]: unknown;
}

export const defaultSettings = (): AppSettings => ({
  appearance: 'system',
  medicationNotifications: true,
  appointmentNotifications: true,
  refillReminders: true,
  timeSensitiveAlerts: true,
  tone: 'gentleBell',
  appleCalendarSync: false,
  googleCalendarSync: false,
  autoSync: true,
  travelTimeZoneAlerts: true,
  appLockWithBiometrics: false,
  shareAnonymousAnalytics: true,
  iCloudBackup: false,
  homeAddress: '',
  assistantNotifications: true,
  shareLocationWithCaregivers: true,
  awarenessCampaigns: true,
  shareHealthWithCaregivers: false,
  waterReminders: false,
  waterIntervalHours: 2,
});

export const appearanceTitles: Record<AppAppearance, string> = { system: 'تلقائي', dark: 'داكن', light: 'فاتح' };
export const toneTitles: Record<NotificationTone, string> = {
  system: 'نغمة النظام',
  gentleBell: 'جرس خفيف',
  waterDrops: 'قطرات ماء',
  softChime: 'رنين هادئ',
  familiarVoice: 'تنبيه منطوق بالعربية',
};

/** اللقطة الكاملة كما يكتبها iOS (CloudSnapshot)؛ أي حقل غير معروف يُمرَّر كما هو. */
export interface Snapshot {
  updatedAt: string;
  profile?: MedicalProfile | null;
  medications: MedicationInfo[];
  items: ReminderItem[];
  caregivers: Caregiver[];
  safeZone?: SafeZone | null;
  settings?: AppSettings | null;
  [key: string]: unknown;
}

export const emptySnapshot = (): Snapshot => ({
  updatedAt: isoDate(new Date(0)),
  profile: null,
  medications: [],
  items: [],
  caregivers: [],
  safeZone: null,
  settings: null,
});

/** يطبّع لقطة قادمة من السحاب أو القرص: مصفوفات مضمونة وقيم افتراضية للحقول الناقصة. */
export function normalizeSnapshot(raw: Partial<Snapshot> | null | undefined): Snapshot {
  const base = emptySnapshot();
  if (!raw) return base;
  return {
    ...raw,
    updatedAt: raw.updatedAt ?? base.updatedAt,
    profile: raw.profile ?? null,
    medications: Array.isArray(raw.medications) ? raw.medications : [],
    items: Array.isArray(raw.items) ? raw.items : [],
    caregivers: Array.isArray(raw.caregivers) ? (raw.caregivers as Caregiver[]) : [],
    safeZone: raw.safeZone ?? null,
    settings: raw.settings ?? null,
  };
}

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

// MARK: - مشتقات الأدوية (HomeModel.swift)

export const OVERDUE_GRACE_MS = 15 * 60 * 1000;

/** المدة التي تُتاح فيها أزرار الجرعة (تناول، تأجيل، تخطٍّ) قبل موعدها؛ صفر: لا إجراء قبل حلول الموعد (ReminderItem.doseActionLeadTime). */
export const DOSE_ACTION_LEAD_MS = 0;

/** هل يمكن التصرف في هذه الجرعة الآن؟ المعلّقة التي حان وقتها أو فات (المتأخرة والفائتة تبقى قابلة للتأكيد). */
export function isDoseActionable(item: Pick<ReminderItem, 'status' | 'time'>, now: number = Date.now()): boolean {
  return item.status === 'pending' && new Date(item.time).getTime() - DOSE_ACTION_LEAD_MS <= now;
}

/** جرعة معلّقة لم يحن وقتها بعد: تُعرض للعلم فقط بلا أزرار. */
export function isDoseUpcoming(item: Pick<ReminderItem, 'status' | 'time'>, now: number = Date.now()): boolean {
  return item.status === 'pending' && !isDoseActionable(item, now);
}

/** أعلن المستخدم انتهاء فترة العلاج: لا جرعات قادمة ولا تذكير بإعادة الصرف. */
export function isCourseFinished(m: MedicationInfo): boolean {
  return !!m.courseEndedAt;
}

/** عنوان نهاية العلاج بحسب سببه («انتهى العلاج» افتراضياً للقطات الأقدم). */
export function courseEndTitle(m: MedicationInfo): string {
  return courseEndTitles[m.courseEndReason ?? 'finished'] ?? courseEndTitles.finished;
}

/** هل أوقف الطبيب هذا الدواء؟ (يُعرض بشارة مميزة ولا يُقترح استئنافه تلقائياً). */
export function isStoppedByDoctor(m: MedicationInfo): boolean {
  return !!m.courseEndedAt && m.courseEndReason === 'stoppedByDoctor';
}

/** بعد ربع ساعة من الموعد تُعدّ الجرعة المعلّقة متأخرة. */
export function isDoseOverdue(item: Pick<ReminderItem, 'status' | 'time'>, now: number = Date.now()): boolean {
  return item.status === 'pending' && new Date(item.time).getTime() + OVERDUE_GRACE_MS < now;
}

/** عنوان حالة الجرعة للبطاقات والسجل: يميّز سبب التخطّي (نفد المخزون، أوقفه الطبيب) عن التخطّي العادي. */
export function doseStatusTitle(item: Pick<ReminderItem, 'status' | 'time' | 'skipReason'>, now: number = Date.now()): string {
  switch (item.status) {
    case 'taken':
      return 'تم التناول';
    case 'skipped':
      return item.skipReason && item.skipReason !== 'other' && item.skipReason !== 'forgot' && item.skipReason !== 'notNeeded'
        ? skipReasonTitles[item.skipReason]
        : 'تم التخطي';
    default:
      if (isDoseOverdue(item, now)) return 'متأخرة';
      return isDoseActionable(item, now) ? 'حان وقتها' : 'قادمة';
  }
}

/** مدد التأجيل المتاحة بالدقائق (SnoozeOption في iOS). */
export const snoozeOptions: { minutes: number; title: string }[] = [
  { minutes: 10, title: '١٠ دقائق' },
  { minutes: 15, title: 'ربع ساعة' },
  { minutes: 30, title: 'نصف ساعة' },
  { minutes: 60, title: 'ساعة' },
  { minutes: 120, title: 'ساعتان' },
];

/**
 * جرعات اليوم مقسّمة لتجربة المريض: ما يجب أخذه الآن (حان وقته أو تأخر)، وما لم يحن وقته بعد (يبقى مطوياً
 * حتى موعده)، وما حُسم (أُخذ أو تُخطّي). الترتيب الزمني محفوظ داخل كل مجموعة.
 */
export interface DoseGroups {
  dueNow: ReminderItem[];
  upcoming: ReminderItem[];
  done: ReminderItem[];
}

export function groupDoses(doses: ReminderItem[], now: number = Date.now()): DoseGroups {
  const sorted = [...doses].sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
  return {
    dueNow: sorted.filter((d) => isDoseActionable(d, now)),
    upcoming: sorted.filter((d) => isDoseUpcoming(d, now)),
    done: sorted.filter((d) => d.status !== 'pending'),
  };
}

/** الدواء المنتهي علاجه لا يُعدّ منخفض المخزون (لا تنبيه ولا بطاقة إعادة صرف). */
export function isLowStock(m: MedicationInfo): boolean {
  return !isCourseFinished(m) && m.remainingCount <= m.lowStockThreshold;
}

export function stockFraction(m: MedicationInfo): number {
  if (!m.packageSize) return 0;
  return Math.min(1, Math.max(0, m.remainingCount / m.packageSize));
}

export function dosesOf(items: ReminderItem[], name: string): ReminderItem[] {
  return items
    .filter((item) => item.type === 'medication' && item.title === name)
    .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
}

export interface MedicationOverview {
  info: MedicationInfo;
  nextDose: Date | null;
  /** أوقات اليوم المميزة بالدقائق من منتصف الليل. */
  dailyMinutes: number[];
  repeatSummary: string;
  totalDoses: number;
  takenDoses: number;
}

const minutesOf = (date: Date) => date.getHours() * 60 + date.getMinutes();
const startOfDay = (date: Date) => new Date(date.getFullYear(), date.getMonth(), date.getDate());

function repeatSummary(doses: ReminderItem[]): string {
  const days = [...new Set(doses.map((d) => startOfDay(new Date(d.time)).getTime()))].sort((a, b) => a - b);
  if (days.length === 0) return '—';
  if (days.length === 1) return doses.length > 1 ? `كل ${Math.floor(24 / Math.max(doses.length, 1))} ساعات` : 'مرة واحدة';
  const span = Math.round((days[days.length - 1] - days[0]) / 86400000) + 1;
  const perDay = Math.floor(doses.length / days.length);
  if (days.length === span) return perDay > 1 ? `يومياً، ${perDay} مرات` : 'يومياً';
  return 'أيام محددة';
}

export function medicationOverviews(snapshot: Pick<Snapshot, 'items' | 'medications'>, now = new Date()): MedicationOverview[] {
  return snapshot.medications
    .map((info) => {
      const doses = dosesOf(snapshot.items, info.name);
      const graceEdge = now.getTime() - OVERDUE_GRACE_MS;
      const next =
        doses.find((d) => d.status === 'pending' && new Date(d.time).getTime() >= graceEdge) ?? doses.find((d) => d.status === 'pending');
      const seen = new Set<number>();
      const dailyMinutes: number[] = [];
      for (const dose of doses) {
        const m = minutesOf(new Date(dose.time));
        if (!seen.has(m)) {
          seen.add(m);
          dailyMinutes.push(m);
        }
      }
      dailyMinutes.sort((a, b) => a - b);
      const due = doses.filter((d) => new Date(d.time) <= now);
      return {
        info,
        nextDose: next ? new Date(next.time) : null,
        dailyMinutes,
        repeatSummary: repeatSummary(doses),
        totalDoses: due.length,
        takenDoses: due.filter((d) => d.status === 'taken').length,
      };
    })
    .sort(
      (a, b) =>
        Number(isCourseFinished(a.info)) - Number(isCourseFinished(b.info)) ||
        (a.nextDose?.getTime() ?? Infinity) - (b.nextDose?.getTime() ?? Infinity)
    );
}

export interface DayAdherence {
  day: Date;
  taken: number;
  skipped: number;
  missed: number;
}

export function adherenceHistory(items: ReminderItem[], name: string, days = 7, now = new Date()): DayAdherence[] {
  const doses = dosesOf(items, name);
  const today = startOfDay(now);
  const result: DayAdherence[] = [];
  for (let offset = days - 1; offset >= 0; offset--) {
    const day = new Date(today);
    day.setDate(today.getDate() - offset);
    const dayDoses = doses.filter((d) => isSameDay(new Date(d.time), day) && new Date(d.time) <= now);
    result.push({
      day,
      taken: dayDoses.filter((d) => d.status === 'taken').length,
      skipped: dayDoses.filter((d) => d.status === 'skipped').length,
      missed: dayDoses.filter((d) => d.status === 'pending').length,
    });
  }
  return result;
}

// MARK: - التنبيهات (HomeModel.alertFeed)

export interface AlertFeed {
  overdue: ReminderItem[];
  dueNow: ReminderItem[];
  lowStock: MedicationInfo[];
  laterToday: ReminderItem[];
  upcomingAppointments: ReminderItem[];
}

export function alertFeed(snapshot: Pick<Snapshot, 'items' | 'medications'>, now = new Date()): AlertFeed {
  const feed: AlertFeed = { overdue: [], dueNow: [], lowStock: [], laterToday: [], upcomingAppointments: [] };
  const sorted = [...snapshot.items].sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
  const nowMs = now.getTime();
  for (const item of sorted) {
    const time = new Date(item.time);
    if (!isSameDay(time, now)) continue;
    if (item.type === 'medication' && item.status === 'pending') {
      if (time.getTime() + OVERDUE_GRACE_MS < nowMs) feed.overdue.push(item);
      else if (time.getTime() <= nowMs + OVERDUE_GRACE_MS) feed.dueNow.push(item);
      else feed.laterToday.push(item);
    } else if (item.type === 'appointment' && time.getTime() > nowMs) {
      feed.laterToday.push(item);
    }
  }
  const weekAhead = nowMs + 7 * 86400000;
  feed.upcomingAppointments = sorted.filter((item) => {
    const t = new Date(item.time);
    return item.type === 'appointment' && !isSameDay(t, now) && t.getTime() > nowMs && t.getTime() <= weekAhead;
  });
  feed.lowStock = snapshot.medications.filter(isLowStock);
  return feed;
}

export const alertUrgentCount = (feed: AlertFeed) => feed.overdue.length + feed.lowStock.length;
export const alertFeedIsEmpty = (feed: AlertFeed) =>
  !feed.overdue.length && !feed.dueNow.length && !feed.lowStock.length && !feed.laterToday.length && !feed.upcomingAppointments.length;

/** أقرب موعد طبي اليوم أو غداً لم ينتهِ بعد (يبقى معروضاً حتى ساعة بعد وقته). */
export function upcomingAppointment(items: ReminderItem[], now = new Date()): ReminderItem | undefined {
  const dayAfterTomorrow = startOfDay(now).getTime() + 2 * 86400000;
  const stillRelevant = now.getTime() - 3600000;
  return items
    .filter((item) => {
      const t = new Date(item.time).getTime();
      return item.type === 'appointment' && item.status === 'pending' && t > stillRelevant && t < dayAfterTomorrow;
    })
    .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime())[0];
}

// MARK: - التقويم الشهري

export function monthlyAdherence(items: ReminderItem[], month: Date, now = new Date()): { taken: number; due: number } {
  const doses = items.filter((item) => {
    const t = new Date(item.time);
    return item.type === 'medication' && t.getFullYear() === month.getFullYear() && t.getMonth() === month.getMonth() && t <= now;
  });
  return { taken: doses.filter((d) => d.status === 'taken').length, due: doses.length };
}

export function appointmentsInMonth(items: ReminderItem[], month: Date): ReminderItem[] {
  return items
    .filter((item) => {
      const t = new Date(item.time);
      return item.type === 'appointment' && t.getFullYear() === month.getFullYear() && t.getMonth() === month.getMonth();
    })
    .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime());
}

export function appointmentConflicts(items: ReminderItem[], month: Date, intervalMs = 3600000): [ReminderItem, ReminderItem][] {
  const list = appointmentsInMonth(items, month);
  const conflicts: [ReminderItem, ReminderItem][] = [];
  for (let i = 0; i < list.length; i++) {
    for (let j = i + 1; j < list.length; j++) {
      if (new Date(list[j].time).getTime() - new Date(list[i].time).getTime() > intervalMs) break;
      conflicts.push([list[i], list[j]]);
    }
  }
  return conflicts;
}

/** أنواع الأحداث لكل يوم (مفتاح `toDateString`) للنقاط الملونة في التقويم. */
export function eventTypesByDay(items: ReminderItem[]): Map<string, Set<ReminderType>> {
  const map = new Map<string, Set<ReminderType>>();
  for (const item of items) {
    const key = new Date(item.time).toDateString();
    const set = map.get(key) ?? new Set<ReminderType>();
    set.add(item.type);
    map.set(key, set);
  }
  return map;
}

// MARK: - تنسيقات عربية

export function formatDate(date: Date, options: Intl.DateTimeFormatOptions = { weekday: 'long', day: 'numeric', month: 'long' }): string {
  return date.toLocaleDateString('ar', options);
}

export function relativeDayTitle(date: Date, now = new Date()): string {
  const diff = Math.round((startOfDay(date).getTime() - startOfDay(now).getTime()) / 86400000);
  if (diff === 0) return 'اليوم';
  if (diff === 1) return 'غداً';
  if (diff === -1) return 'أمس';
  return formatDate(date);
}

export const periodAdverbs: Record<DayPeriod, string> = {
  morning: 'صباحاً',
  afternoon: 'ظهراً',
  evening: 'مساءً',
  night: 'ليلاً',
};

export const toArabicDigits = (value: number | string) => String(value).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[Number(d)]);
