/**
 * يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
 * («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والموقع والتاريخ والوقت
 * ورابطاً مرفقاً إن وُجد. منقول عن MOHAppointmentSMSParser.swift في تطبيق iOS.
 *
 * لا توجد صيغة موحّدة واحدة؛ لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
 */

export interface ParsedAppointment {
  specialty: string;
  location?: string;
  date: Date;
  /** رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد. */
  attachedURL?: string;
}

const arabicGregorianMonths: Record<string, number> = {
  يناير: 1, فبراير: 2, مارس: 3, أبريل: 4, إبريل: 4, مايو: 5,
  يونيو: 6, يونية: 6, يوليو: 7, يولية: 7, أغسطس: 8,
  سبتمبر: 9, أكتوبر: 10, نوفمبر: 11, ديسمبر: 12,
};

/** يتعرّف على رسالة موعد؛ null إن لم يحوِ النص الدلائل اللازمة (موعد + تخصص/موقع + تاريخ صالح). */
export function parseAppointmentSMS(text: string): ParsedAppointment | null {
  const normalized = normalizeDigits(text.trim());
  if (!normalized.includes('موعد')) return null;
  const specialtyLine = extractSpecialtyLine(normalized);
  const date = extractDate(normalized);
  if (!specialtyLine || !date) return null;

  const { specialty, location } = splitSpecialtyLocation(specialtyLine);
  const attachedURL = firstGroup(/(https?:\/\/\S+)/, normalized) ?? undefined;
  return { specialty, location, date, attachedURL };
}

// MARK: - التخصص والموقع

/** بعد كلمة «تخصص» صراحة (موعدي)، وإلا بعد «في» حتى نهاية السطر أو كلمة «بتاريخ». */
function extractSpecialtyLine(text: string): string | null {
  return firstGroup(/تخصص\s*([^\n]+)/, text) ?? firstGroup(/في\s+([^\n]+?)(?:\s*بتاريخ|\n|$)/, text);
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

/** صيغتا التاريخ المعروفتان: "٠٥-نوفمبر-٢٠٢٦" (موعدي)، أو "05/11/2026" يوم/شهر/سنة (صحتي والتجمعات). */
function extractDate(text: string): Date | null {
  const parts = extractDashedArabicMonthDate(text) ?? extractSlashNumericDate(text);
  if (!parts) return null;

  let hour = 0;
  let minute = 0;
  const time = groups(/(\d{1,2}):(\d{2})\s*([صم])/, text, 3);
  if (time) {
    hour = Number(time[0]) || 0;
    minute = Number(time[1]) || 0;
    if (time[2] === 'م' && hour !== 12) hour += 12;
    else if (time[2] === 'ص' && hour === 12) hour = 0;
  }

  const date = new Date(parts.year, parts.month - 1, parts.day, hour, minute, 0, 0);
  // رفض التواريخ غير الصالحة مثل 31/02.
  if (date.getMonth() !== parts.month - 1 || date.getDate() !== parts.day) return null;
  return date;
}

function extractDashedArabicMonthDate(text: string): { day: number; month: number; year: number } | null {
  const g = groups(/(\d{1,2})\s*-\s*([^\d\s-]+)\s*-\s*(\d{4})/, text, 3);
  if (!g) return null;
  const month = arabicGregorianMonths[g[1]];
  if (!month) return null;
  return { day: Number(g[0]), month, year: Number(g[2]) };
}

function extractSlashNumericDate(text: string): { day: number; month: number; year: number } | null {
  const g = groups(/(\d{1,2})\/(\d{1,2})\/(\d{4})/, text, 3);
  if (!g) return null;
  const month = Number(g[1]);
  if (month < 1 || month > 12) return null;
  return { day: Number(g[0]), month, year: Number(g[2]) };
}

/** يحوّل الأرقام العربية (٠-٩) إلى لاتينية لتسهيل الاستخراج. */
function normalizeDigits(text: string): string {
  return text.replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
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
