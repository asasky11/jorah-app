import { parseAppointmentSMS, type ParsedAppointment } from './appointmentSMS';

/**
 * يستخرج بيانات موعد طبي من أي نص: رسالة «موعدي» أو صحتي (لصق)، أو كلام المستخدم المنطوق بصياغة حرة
 * («عندي موعد عيادة الأسنان في مستشفى الملك فهد يوم الأحد الساعة ٥ مساءً»). منقول عن
 * AppointmentTextParser.swift في iOS: يجرّب محلّل رسائل وزارة الصحة أولاً لدقته، ثم الاستخراج المرن.
 */
export function parseAppointmentText(text: string, now: Date = new Date()): ParsedAppointment | null {
  return parseAppointmentSMS(text) ?? parseFreeform(text, now);
}

const weekdays: { names: string[]; weekday: number }[] = [
  { names: ['الأحد', 'الاحد'], weekday: 0 },
  { names: ['الاثنين', 'الإثنين', 'الاتنين'], weekday: 1 },
  { names: ['الثلاثاء', 'التلات'], weekday: 2 },
  { names: ['الأربعاء', 'الاربعاء', 'الاربعا'], weekday: 3 },
  { names: ['الخميس'], weekday: 4 },
  { names: ['الجمعة', 'الجمعه'], weekday: 5 },
  { names: ['السبت'], weekday: 6 },
];

/** كلمات تنهي مقطع التخصص أو الموقع. */
const stopWords = [
  'يوم', 'الساعة', 'الساعه', 'غدا', 'بكرة', 'بكره', 'اليوم', 'بعد غد', 'بتاريخ',
  'الأحد', 'الاحد', 'الاثنين', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الاربعاء', 'الخميس', 'الجمعة', 'السبت',
  'الصباح', 'المساء', 'العصر', 'الظهر',
];

const escapeRegExp = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

function parseFreeform(original: string, now: Date): ParsedAppointment | null {
  const text = normalize(original);
  if (!text) return null;

  const day = extractDay(text, now);
  const time = extractTime(text);
  const location = extractLocation(text);
  const specialty = extractSpecialty(text);

  // لا نقبل نصاً بلا أي دليل على موعد: يلزم يوم أو وقت، ومعه تخصص أو موقع.
  if (!day && !time) return null;
  if (!specialty && !location) return null;

  const base = new Date(day ?? defaultDay(time, now));
  base.setHours(0, 0, 0, 0);
  const [hour, minute] = time ?? [9, 0];
  base.setHours(hour, minute, 0, 0);
  return { specialty: specialty ?? location ?? 'موعد طبي', location, date: base };
}

/** بلا يوم صريح: اليوم إن لم يفُت الوقت المذكور، وإلا غداً. */
function defaultDay(time: [number, number] | null, now: Date): Date {
  const today = new Date(now);
  today.setHours(0, 0, 0, 0);
  if (!time) return today;
  const candidate = new Date(today);
  candidate.setHours(time[0], time[1], 0, 0);
  if (candidate > now) return today;
  const tomorrow = new Date(today);
  tomorrow.setDate(tomorrow.getDate() + 1);
  return tomorrow;
}

function extractDay(text: string, now: Date): Date | null {
  const today = new Date(now);
  today.setHours(0, 0, 0, 0);
  const offset = (days: number) => {
    const date = new Date(today);
    date.setDate(date.getDate() + days);
    return date;
  };

  if (text.includes('بعد غد')) return offset(2);
  if (text.includes('غدا') || text.includes('بكرة') || text.includes('بكره')) return offset(1);
  if (/(^|\s)اليوم(\s|$)/.test(text)) return today;

  // تاريخ رقمي: ٥/١١ أو ٥/١١/٢٠٢٦ (يوم/شهر).
  const numeric = /(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?/.exec(text);
  if (numeric) {
    const day = Number(numeric[1]);
    const month = Number(numeric[2]);
    if (month >= 1 && month <= 12) {
      const year = numeric[3] ? Number(numeric[3]) : today.getFullYear();
      const date = new Date(year, month - 1, day);
      if (!numeric[3] && date < today) date.setFullYear(date.getFullYear() + 1);
      return date;
    }
  }

  // اسم يوم الأسبوع: أقرب يوم قادم (اليوم نفسه يُحسب إن كان هو اليوم المذكور).
  for (const entry of weekdays) {
    if (entry.names.some((name) => text.includes(name))) {
      return offset((entry.weekday - today.getDay() + 7) % 7);
    }
  }
  return null;
}

/** «الساعة ٥ مساءً»، «٥:٣٠ م»، «الساعة ١٠ صباحاً». يشترط كلمة «الساعة» أو نقطتين رأسيتين حتى لا تُفهم أرقام التاريخ كوقت. */
function extractTime(text: string): [number, number] | null {
  const period = '(صباحا|صباح|مساء|عصرا|العصر|ليلا|الليل|ظهرا|الظهر|ص|م)?';
  const match =
    new RegExp(`(?:الساعة|الساعه)\\s*(\\d{1,2})(?::(\\d{2}))?\\s*${period}`).exec(text) ??
    new RegExp(`(\\d{1,2}):(\\d{2})\\s*${period}`).exec(text);
  if (!match) return null;
  let hour = Number(match[1]);
  if (hour > 24) return null;
  const minute = Number(match[2] ?? 0);
  switch (match[3]) {
    case 'مساء': case 'م': case 'عصرا': case 'العصر': case 'ليلا': case 'الليل':
      if (hour < 12) hour += 12;
      break;
    case 'ظهرا': case 'الظهر':
      if (hour < 7) hour += 12;
      break;
    case 'صباحا': case 'صباح': case 'ص':
      if (hour === 12) hour = 0;
      break;
    default:
      // بلا فترة: الساعات ١–٦ تُفهم مساءً، و٧–١١ صباحاً.
      if (hour >= 1 && hour <= 6) hour += 12;
  }
  return [hour % 24, minute];
}

/** التخصص: ما بعد «موعد» حتى أول كلمة توقف أو حرف «في». */
function extractSpecialty(text: string): string | undefined {
  const index = text.indexOf('موعد');
  if (index < 0) return undefined;
  const tail = text.slice(index + 'موعد'.length).trim().replace(/^(طبي|مع|عند|لدي|عندي)\s+/, '');
  const cleaned = cut(tail, ['في', 'بمستشفى', 'بمركز', ...stopWords]);
  return cleaned || undefined;
}

/** الموقع: النص بعد أول كلمة دالة على مكان، حتى كلمة توقف؛ أسماء المنشآت تبقى جزءاً من الاسم. */
function extractLocation(text: string): string | undefined {
  const facilityMarkers = ['مستشفى', 'مركز', 'عيادة', 'مجمع'];
  for (const marker of [...facilityMarkers, 'في', 'عند']) {
    const match = new RegExp(`(^|\\s)${marker}\\s+`).exec(text);
    if (!match) continue;
    const value = cut(text.slice(match.index + match[0].length), stopWords);
    if (!value) continue;
    return facilityMarkers.includes(marker) ? `${marker} ${value}` : value;
  }
  return undefined;
}

/** يقطع النص عند أول كلمة توقف تظهر ككلمة مستقلة. */
function cut(text: string, words: string[]): string {
  let end = text.length;
  for (const word of words) {
    const match = new RegExp(`(^|\\s)${escapeRegExp(word.trim())}(\\s|$)`).exec(text);
    if (match) end = Math.min(end, match.index);
  }
  return text.slice(0, end).trim();
}

/** يوحّد الأرقام ويزيل التنوين وعلامات الترقيم ليسهل المطابقة (الهمزات تبقى ليُعرض الاسم كما نُطق). */
function normalize(text: string): string {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return text
    .replace(/[٠-٩]/g, (digit) => String(digits.indexOf(digit)))
    .replace(/[ً-ٍ]/g, '')
    .replace(/[،,\n]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}
