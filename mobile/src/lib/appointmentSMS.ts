/**
 * يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
 * («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والموقع والتاريخ والوقت
 * ورابطاً مرفقاً إن وُجد. منقول عن MOHAppointmentSMSParser.swift في تطبيق iOS.
 *
 * لا توجد صيغة موحّدة واحدة؛ لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
 * يتسامح مع فواصل الأسطر والرموز الخفية التي تضيفها تطبيقات الرسائل عند النسخ.
 */

export interface ParsedAppointment {
  specialty: string;
  location?: string;
  date: Date;
  /** هل ذكرت الرسالة وقتاً صريحاً؛ إن لم تذكره يبقى وقت الموعد على منتصف الليل ويُترك للمستخدم ضبطه. */
  hasTime: boolean;
  /** رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد. */
  attachedURL?: string;
}

/** التخصص الافتراضي حين تحوي الرسالة تاريخ موعد دون ذكر العيادة («موعد طبي»). */
export const fallbackSpecialty = 'طبي';

const gregorianMonths: Record<string, number> = {
  يناير: 1, فبراير: 2, مارس: 3, أبريل: 4, إبريل: 4, ابريل: 4, مايو: 5,
  يونيو: 6, يونية: 6, يوليو: 7, يولية: 7, أغسطس: 8, اغسطس: 8,
  سبتمبر: 9, أكتوبر: 10, اكتوبر: 10, نوفمبر: 11, ديسمبر: 12,
  jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6,
  jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12,
};

/** يتعرّف على رسالة موعد؛ null إن لم يحوِ النص الدلائل اللازمة (كلمة موعد + تاريخ صالح). */
export function parseAppointmentSMS(text: string): ParsedAppointment | null {
  const normalized = normalize(text);
  if (!normalized.includes('موعد') && !normalized.toLowerCase().includes('appointment')) return null;
  const extracted = extractDate(normalized);
  if (!extracted) return null;

  let specialty = fallbackSpecialty;
  let location = labeledValue('(?:المنشأة|المنشاة|المستشفى|المركز الصحي|الموقع|المكان)', normalized);
  const specialtyLine = extractSpecialtyLine(normalized);
  if (specialtyLine) {
    const split = splitSpecialtyLocation(specialtyLine);
    specialty = split.specialty;
    location = location ?? split.location;
  }
  const attachedURL = firstGroup(/(https?:\/\/\S+)/, normalized) ?? undefined;
  return { specialty, location, date: extracted.date, hasTime: extracted.hasTime, attachedURL };
}

// MARK: - التخصص والموقع

const fieldEnd = '(?:\\s*(?:بتاريخ|التاريخ|يوم|الموافق|الساعة|في تمام)|\\n|$)';

/** بعد كلمة «تخصص» صراحة (موعدي)، ثم «العيادة:»، وإلا بعد «في» حتى نهاية السطر أو كلمة «بتاريخ». */
function extractSpecialtyLine(text: string): string | null {
  const candidate =
    firstGroup(new RegExp(`تخصص\\s*[:：]?\\s*([^\\n]+?)${fieldEnd}`, 'm'), text) ??
    labeledValue('(?:العيادة|عيادة)', text) ??
    firstGroup(new RegExp(`(?:^|\\s)في\\s+([^\\n]+?)${fieldEnd}`, 'm'), text);
  if (!candidate) return null;
  // لا نقبل سطراً يبدأ برقم (مثل "في 05/11/2026") كاسم عيادة.
  const cleaned = candidate.replace(/^[\s.,:،]+|[\s.,:،]+$/g, '');
  if (!cleaned || /^\d/.test(cleaned)) return null;
  return cleaned;
}

/** قيمة بعد عنوان صريح مثل "العيادة: الباطنية" أو "المنشأة : مستشفى الملك فهد". */
function labeledValue(label: string, text: string): string | undefined {
  const value = firstGroup(new RegExp(`${label}\\s*[:：]\\s*([^\\n]+)`), text)?.replace(/^[\s.,،]+|[\s.,،]+$/g, '');
  if (!value || value.includes('http')) return undefined;
  return value;
}

/** يفصل "البصريات - باقدو- الدويخلة" إلى التخصص الأول والموقع (بقية الأجزاء). */
function splitSpecialtyLocation(line: string): { specialty: string; location?: string } {
  const parts = line
    .split('-')
    .map((part) => part.trim())
    .filter((part) => part.length > 0);
  if (parts.length === 0) return { specialty: line.trim() };
  const rest = parts.slice(1).join(' - ');
  return { specialty: parts[0], location: rest.length ? rest : undefined };
}

// MARK: - التاريخ والوقت

interface DateParts {
  day: number;
  month: number;
  year: number;
}

/**
 * صيغ التاريخ المعروفة: "٠٥-نوفمبر-٢٠٢٦" (موعدي)، "05/11/2026" يوم/شهر/سنة (صحتي والتجمعات)،
 * "2026-11-05" سنة/شهر/يوم، أو "5 نوفمبر 2026". السنوات الهجرية (١٤xx) تُحوَّل من تقويم أم القرى،
 * ويُفضَّل التاريخ الميلادي إن ذكرت الرسالة التاريخين معاً.
 */
function extractDate(text: string): { date: Date; hasTime: boolean } | null {
  const candidates = [...namedMonthDates(text), ...yearFirstNumericDates(text), ...dayFirstNumericDates(text)];
  const time = extractTime(text);
  const hour = time?.hour ?? 0;
  const minute = time?.minute ?? 0;

  const gregorian = candidates.find((parts) => parts.year >= 1600);
  if (gregorian) {
    const date = new Date(gregorian.year, gregorian.month - 1, gregorian.day, hour, minute, 0, 0);
    // رفض التواريخ غير الصالحة مثل 31/02.
    if (date.getMonth() !== gregorian.month - 1 || date.getDate() !== gregorian.day) return null;
    return { date, hasTime: time != null };
  }
  const hijri = candidates[0];
  if (!hijri) return null;
  const date = hijriToGregorian(hijri);
  if (!date) return null;
  date.setHours(hour, minute, 0, 0);
  return { date, hasTime: time != null };
}

function namedMonthDates(text: string): DateParts[] {
  return allGroups(/(\d{1,2})\s*[-/ ]\s*([^\d\s\-/]+)\s*[-/ ]\s*(\d{4})/g, text, 3).flatMap((g) => {
    const day = Number(g[0]);
    const month = gregorianMonths[g[1]] ?? gregorianMonths[g[1].toLowerCase().slice(0, 3)];
    if (!month || day < 1 || day > 31) return [];
    return [{ day, month, year: Number(g[2]) }];
  });
}

function yearFirstNumericDates(text: string): DateParts[] {
  return allGroups(/(\d{4})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})(?!\d)/g, text, 3).flatMap((g) => {
    const parts = { year: Number(g[0]), month: Number(g[1]), day: Number(g[2]) };
    return isValidParts(parts) ? [parts] : [];
  });
}

function dayFirstNumericDates(text: string): DateParts[] {
  return allGroups(/(?:^|[^\d])(\d{1,2})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{4})/g, text, 3).flatMap((g) => {
    const parts = { day: Number(g[0]), month: Number(g[1]), year: Number(g[2]) };
    return isValidParts(parts) ? [parts] : [];
  });
}

function isValidParts({ day, month }: DateParts): boolean {
  return month >= 1 && month <= 12 && day >= 1 && day <= 31;
}

/** "10:30 ص"، "10:30 مساءً"، "10:30 PM"، أو "14:30" بنظام ٢٤ ساعة. */
function extractTime(text: string): { hour: number; minute: number } | null {
  const match = /(\d{1,2})\s*[:：]\s*(\d{2})(?:\s*[:：]\s*\d{2})?\s*(ص|م|am|pm|a\.m\.|p\.m\.)?/.exec(text.toLowerCase());
  if (!match) return null;
  let hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour > 23 || minute > 59) return null;
  const suffix = match[3] ?? '';
  if (['م', 'pm', 'p.m.'].includes(suffix) && hour < 12) hour += 12;
  if (['ص', 'am', 'a.m.'].includes(suffix) && hour === 12) hour = 0;
  return { hour, minute };
}

/**
 * يحوّل تاريخاً هجرياً (أم القرى) إلى ميلادي بالبحث حول تقدير تقريبي ومطابقة تنسيق Intl؛
 * null إن لم يدعم محرك JavaScript تقويم أم القرى.
 */
function hijriToGregorian({ day, month, year }: DateParts): Date | null {
  try {
    const formatter = new Intl.DateTimeFormat('en-u-ca-islamic-umalqura-nu-latn', { day: 'numeric', month: 'numeric', year: 'numeric' });
    // بداية التقويم الهجري 16 يوليو 622م، والسنة الهجرية ≈ 354.367 يوماً.
    const estimate = Date.UTC(622, 6, 16) + ((year - 1) * 354.367 + (month - 1) * 29.53 + (day - 1)) * 86_400_000;
    for (let offset = -45; offset <= 45; offset++) {
      const candidate = new Date(estimate + offset * 86_400_000);
      const parts = formatter.formatToParts(candidate);
      const value = (type: string) => Number(parts.find((p) => p.type === type)?.value);
      if (value('day') === day && value('month') === month && value('year') === year) {
        return new Date(candidate.getFullYear(), candidate.getMonth(), candidate.getDate());
      }
    }
  } catch {
    // لا دعم لتقويم أم القرى.
  }
  return null;
}

// MARK: - تطبيع النص

/**
 * يزيل علامات الاتجاه الخفية (التي تضيفها تطبيقات الرسائل عند النسخ) والتطويل، ويوحّد الأرقام العربية
 * والفارسية إلى لاتينية، والشرطات المختلفة إلى "-"؛ بدون ذلك تفشل أنماط التاريخ على نص يبدو سليماً.
 */
export function normalize(text: string): string {
  return text
    .normalize('NFKC')
    .replace(/[‎‏؜​-‍﻿‪-‮⁦-⁩ـ]/g, '')
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d)))
    .replace(/[–—−‐]/g, '-')
    .replace(/٫/g, ':')
    .replace(/ /g, ' ')
    .replace(/\r\n?/g, '\n')
    .trim();
}

// MARK: - أدوات مطابقة عامة

function firstGroup(pattern: RegExp, text: string): string | null {
  return groups(pattern, text, 1)?.[0] ?? null;
}

function groups(pattern: RegExp, text: string, count: number): string[] | null {
  const match = pattern.exec(text);
  if (!match || match.length <= count) return null;
  const result: string[] = [];
  for (let index = 1; index <= count; index++) {
    const value = match[index];
    if (value == null) return null;
    result.push(value.trim());
  }
  return result;
}

/** مجموعات كل المطابقات بالترتيب؛ ليُجرَّب المرشح التالي إن لم يكن الأول تاريخاً صالحاً. */
function allGroups(pattern: RegExp, text: string, count: number): string[][] {
  return [...text.matchAll(pattern)].flatMap((match) => {
    const values = match.slice(1, count + 1);
    return values.length === count && values.every((v) => v != null) ? [values.map((v) => v.trim())] : [];
  });
}
