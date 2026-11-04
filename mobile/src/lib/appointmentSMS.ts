/**
 * يتعرّف على رسائل تذكير/تأكيد المواعيد الصادرة من منظومات وزارة الصحة المختلفة
 * («موعدي»، تطبيق صحتي، وتأكيدات التجمعات الصحية)، ويستخرج التخصص والطبيب والموقع والتاريخ والوقت
 * ورابطاً مرفقاً إن وُجد. منقول عن MOHAppointmentSMSParser.swift في تطبيق iOS، وأي تغيير هنا يُنقل إليه.
 *
 * لا توجد صيغة موحّدة واحدة؛ لذا يُجرَّب أكثر من نمط لكل حقل بالترتيب الأكثر تحديداً أولاً.
 * يتسامح مع فواصل الأسطر والرموز الخفية التي تضيفها تطبيقات الرسائل عند النسخ، ويفهم نص شاشة
 * «تفاصيل الموعد» في صحتي حيث يأتي كل عنوان («المنشأة»، «العيادة:»، «الطبيب»…) في سطر وقيمته في السطر التالي.
 *
 * الموقع يبقى اسم المكان المقصود فقط، لأنه يُفتح في الخرائط ويُستخدم لرصد الوصول؛ وما سواه من تفاصيل
 * ثانوية (نوع الموعد، رمزه، اسم المراجع، الرابط) يذهب إلى الملاحظات.
 */

export interface ParsedAppointment {
  specialty: string;
  /** اسم الطبيب كما ورد («د. محمد القحطاني»)، إن ذُكر. */
  doctor?: string;
  /** اسم المكان المقصود فقط (المستشفى أو المركز وحيّه)، أو رابط خرائط إن لم يُذكر اسم. */
  location?: string;
  date: Date;
  /** هل ذكرت الرسالة وقتاً صريحاً؛ إن لم تذكره يبقى وقت الموعد على منتصف الليل ويُترك للمستخدم ضبطه. */
  hasTime: boolean;
  /** رابط مرفق بالرسالة (موقع على خرائط قوقل أو رابط تأكيد حضور)، إن وُجد. */
  attachedURL?: string;
  /** تفاصيل ثانوية لحقل الملاحظات (نوع الموعد، رمزه، اسم المراجع، والرابط إن لم يكن هو الموقع). */
  notes?: string;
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

  const fields = labeledFields(normalized);
  let specialty = fallbackSpecialty;
  let location = fields.location ?? labeledValue(`(?:${locationLabels})`, normalized);
  if (fields.clinic) {
    specialty = fields.clinic;
  } else {
    const specialtyLine = extractSpecialtyLine(normalized);
    if (specialtyLine) {
      const split = splitSpecialtyLocation(specialtyLine);
      specialty = split.specialty;
      location = location ?? split.location;
    }
  }
  location = location ? cleanLocation(location) : undefined;
  const doctorPhrase = firstGroup(new RegExp(`مع\\s+((?:الدكتورة|الدكتور|د\\s*\\.)\\s*[^\\n،,]+?)(?=\\s+في\\s|\\s*[،,]|${fieldEnd})`, 'm'), normalized);
  const doctor = fields.doctor ?? (doctorPhrase ? cutAtFieldEnd(doctorPhrase) : undefined);

  const attachedURL = firstGroup(/(https?:\/\/\S+)/, normalized) ?? undefined;
  // رابط الخرائط يصلح موقعاً حين لا تذكر الرسالة اسم المكان؛ وإلا يبقى في الملاحظات.
  if (!location && attachedURL && isMapsLink(attachedURL)) location = attachedURL;

  const notes: string[] = [];
  if (fields.type) notes.push(`نوع الموعد: ${fields.type}`);
  if (fields.code) notes.push(`رمز الموعد: ${fields.code}`);
  if (fields.patient) notes.push(`المراجع: ${fields.patient}`);
  if (attachedURL && attachedURL !== location) notes.push(`رابط من الرسالة: ${attachedURL}`);

  return {
    specialty,
    doctor,
    location,
    date: extracted.date,
    hasTime: extracted.hasTime,
    attachedURL,
    notes: notes.length ? notes.join('، ') : undefined,
  };
}

// MARK: - الحقول المعنونة (صورة شاشة صحتي)

type Field = 'location' | 'clinic' | 'doctor' | 'type' | 'code' | 'patient' | 'other';

const locationLabels = 'المنشأة|المنشاة|المستشفى|المركز الصحي|الموقع|المكان|العنوان|مكان الموعد';

/**
 * العناوين المعروفة، الأطول أولاً حيث يتداخل عنوانان. `other` عنوان بلا قيمة نحتاجها، يُعرَّف فقط
 * كي لا يُؤخذ سطره قيمةً لعنوان قبله.
 */
const fieldLabels: [Field, string][] = [
  ['location', locationLabels],
  ['clinic', 'العيادة|عيادة|القسم'],
  ['doctor', 'اسم الطبيب|الطبيبة|الطبيب|الدكتورة|الدكتور'],
  ['type', 'نوع الموعد|نوع الزيارة'],
  ['code', 'رمز الموعد|رقم الموعد|رقم الحجز|رمز الحجز'],
  ['patient', 'اسم المراجع|المراجع|اسم المريض|المريض'],
  ['other', 'التاريخ والوقت|تاريخ الموعد|التاريخ|الوقت|حالة الموعد|الحالة'],
];

/** يقرأ "العنوان: القيمة" في سطر واحد، أو العنوان وحده في سطر وقيمته في السطر التالي. */
function labeledFields(text: string): Partial<Record<Field, string>> {
  const lines = text
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line.length > 0);
  const result: Partial<Record<Field, string>> = {};
  lines.forEach((line, index) => {
    const label = labelMatch(line);
    if (!label || label.field === 'other' || result[label.field]) return;
    let value = label.inline;
    if (value == null && index + 1 < lines.length && !labelMatch(lines[index + 1])) value = lines[index + 1];
    const cleaned = value != null ? cutAtFieldEnd(value) : undefined;
    if (cleaned) result[label.field] = cleaned;
  });
  return result;
}

/**
 * العنوان الذي يبدأ به السطر وقيمته المضمّنة إن وُجدت؛ null إن لم يكن السطر سطر عنوان.
 * بلا نقطتين يُقبل العنوان فقط إن كان وحده في سطره، كي لا يُقطع اسم مثل «المستشفى التخصصي».
 */
function labelMatch(line: string): { field: Field; inline?: string } | null {
  for (const [field, labels] of fieldLabels) {
    const match = new RegExp(`^(?:${labels})\\s*([:：])?\\s*(.*)$`).exec(line);
    if (!match) continue;
    const rest = (match[2] ?? '').trim();
    // بقايا التعرف الضوئي بعد العنوان (مثل "العيادة:V") ليست قيمة.
    if (/^[^ء-ي\d]{0,2}$/.test(rest)) return { field };
    if (match[1] != null) return { field, inline: rest };
  }
  return null;
}

// MARK: - التخصص والموقع

/** نهاية حقل داخل جملة: كلمة تبدأ حقلاً آخر (التاريخ أو الوقت) أو نهاية السطر. */
const fieldEnd = '(?:\\s*(?:بتاريخ|التاريخ|يوم|الموافق|الساعة|في تمام)|\\n|$)';

/** يقطع القيمة عند أول كلمة تبدأ حقلاً آخر أو تعليمات، ويزيل علامات الترقيم من طرفيها. */
function cutAtFieldEnd(value: string): string | undefined {
  const stop = /(?:بتاريخ|التاريخ|يوم\s|الموافق|الساعة|في تمام|رقم الموعد|رمز الموعد|رقم الحجز|يرجى|نرجو|الرجاء|للاستفسار|لإلغاء|لالغاء|للإلغاء|للتأكيد|لتأكيد|https?:\/\/|\n)/.exec(value);
  const cut = stop ? value.slice(0, stop.index) : value;
  const trimmed = cut.replace(/^[\s.,:،\-()]+|[\s.,:،\-()]+$/g, '');
  return trimmed || undefined;
}

/** الموقع اسم المكان فقط: يُقطع عند بداية حقل آخر، ويُرفض إن بقي فيه تاريخ أو وقت أو كان أطول من عنوان معقول. */
function cleanLocation(raw: string): string | undefined {
  const cut = cutAtFieldEnd(raw);
  if (!cut || [...cut].length > 80) return undefined;
  if (/\d{1,2}\s*[:：]\s*\d{2}|\d{1,4}\s*[/\-.]\s*\d{1,2}\s*[/\-.]\s*\d{1,4}/.test(cut)) return undefined;
  return cut;
}

function isMapsLink(url: string): boolean {
  const lowered = url.toLowerCase();
  return lowered.includes('maps') || lowered.includes('goo.gl');
}

/**
 * بعد كلمة «تخصص» صراحة (موعدي)، وإلا بعد «في» حتى نهاية السطر أو كلمة «بتاريخ».
 * «العيادة» المعنونة تُقرأ قبل ذلك في labeledFields.
 */
function extractSpecialtyLine(text: string): string | null {
  const candidate =
    firstGroup(new RegExp(`تخصص\\s*[:：]?\\s*([^\\n]+?)${fieldEnd}`, 'm'), text) ??
    firstGroup(new RegExp(`(?:^|\\s)في\\s+([^\\n]+?)${fieldEnd}`, 'm'), text);
  if (!candidate) return null;
  // لا نقبل سطراً يبدأ برقم (مثل "في 05/11/2026") ولا بعنوان حقل آخر (مثل "في المكان: …") كاسم عيادة.
  const cleaned = candidate.replace(/^[\s.,:،]+|[\s.,:،]+$/g, '');
  if (!cleaned || /^\d/.test(cleaned) || labelMatch(cleaned)) return null;
  return cleaned;
}

/** قيمة بعد عنوان صريح في وسط سطر، مثل "موعدك في المنشأة: مستشفى الملك فهد". */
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
  /** موضع آخر حرف من التاريخ في النص، لمعرفة سطره والبحث عن الوقت فيه أولاً. */
  offset: number;
}

/**
 * صيغ التاريخ المعروفة: "٠٥-نوفمبر-٢٠٢٦" (موعدي)، "05/11/2026" يوم/شهر/سنة (صحتي والتجمعات)،
 * "2026-11-05" سنة/شهر/يوم، أو "5 نوفمبر, 2026". السنوات الهجرية (١٤xx) تُحوَّل من تقويم أم القرى،
 * ويُفضَّل التاريخ الميلادي إن ذكرت الرسالة التاريخين معاً.
 */
function extractDate(text: string): { date: Date; hasTime: boolean } | null {
  const candidates = [...namedMonthDates(text), ...yearFirstNumericDates(text), ...dayFirstNumericDates(text)];
  const chosen = candidates.find((parts) => parts.year >= 1600) ?? candidates[0];
  if (!chosen) return null;
  const time = extractTime(text, lineAt(text, chosen.offset));
  const hour = time?.hour ?? 0;
  const minute = time?.minute ?? 0;

  if (chosen.year >= 1600) {
    const date = new Date(chosen.year, chosen.month - 1, chosen.day, hour, minute, 0, 0);
    // رفض التواريخ غير الصالحة مثل 31/02.
    if (date.getMonth() !== chosen.month - 1 || date.getDate() !== chosen.day) return null;
    return { date, hasTime: time != null };
  }
  const date = hijriToGregorian(chosen);
  if (!date) return null;
  date.setHours(hour, minute, 0, 0);
  return { date, hasTime: time != null };
}

/**
 * "05-نوفمبر-2026" أو "5 نوفمبر, 2026" أو "05-Nov-2026": يوم ثم اسم شهر ثم سنة. إن لم تتبع السنة الشهر مباشرة
 * تؤخذ أول سنة في بقية السطر، لأن التعرف الضوئي يخلط ترتيب "05 نوفمبر, 2026 , (10:00 ص" إلى "05 نوفمبر 10:00) 2026 ص".
 */
function namedMonthDates(text: string): DateParts[] {
  return [...text.matchAll(/(?:^|[^\d])(\d{1,2})\s*[-/ ]\s*([^\d\s\-/,،()]+)/g)].flatMap((match) => {
    const day = Number(match[1]);
    const token = match[2];
    const month = gregorianMonths[token] ?? gregorianMonths[token.toLowerCase().slice(0, 3)];
    if (!month || day < 1 || day > 31) return [];
    const end = match.index + match[0].length;
    const after = text.slice(end);
    const year = Number(
      /^\s*[-/ ,،]?\s*(\d{4})(?!\d)/.exec(after)?.[1] ?? /(?:^|[^\d])((?:1[34]|20)\d{2})(?!\d)/.exec(after.split('\n')[0])?.[1] ?? NaN,
    );
    if (!year) return [];
    return [{ day, month, year, offset: end - 1 }];
  });
}

function yearFirstNumericDates(text: string): DateParts[] {
  return [...text.matchAll(/(\d{4})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})(?!\d)/g)].flatMap((match) => {
    const parts = { year: Number(match[1]), month: Number(match[2]), day: Number(match[3]), offset: match.index + match[0].length - 1 };
    return isValidParts(parts) ? [parts] : [];
  });
}

function dayFirstNumericDates(text: string): DateParts[] {
  return [...text.matchAll(/(?:^|[^\d])(\d{1,2})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{4})/g)].flatMap((match) => {
    const parts = { day: Number(match[1]), month: Number(match[2]), year: Number(match[3]), offset: match.index + match[0].length - 1 };
    return isValidParts(parts) ? [parts] : [];
  });
}

function isValidParts({ day, month }: DateParts): boolean {
  return month >= 1 && month <= 12 && day >= 1 && day <= 31;
}

function lineAt(text: string, offset: number): string {
  const start = text.lastIndexOf('\n', offset) + 1;
  const end = text.indexOf('\n', offset);
  return text.slice(start, end < 0 ? text.length : end);
}

/**
 * الوقت في سطر التاريخ أولاً (مثل "(10:00 ص - 10:08 ص)" فيؤخذ وقت البداية)، وإلا في بقية النص
 * بعد تجاهل سطر أول لا يحوي إلا وقتاً: في صورة الشاشة هو ساعة شريط الحالة لا وقت الموعد.
 */
function extractTime(text: string, dateLine: string): { hour: number; minute: number } | null {
  const inDateLine = timeIn(dateLine, true);
  if (inDateLine) return inDateLine;
  const lines = text.split('\n');
  if (lines.length && /^\s*\d{1,2}\s*[:：]\s*\d{2}\s*$/.test(lines[0])) lines.shift();
  return timeIn(lines.join('\n'), false);
}

/**
 * "10:30 ص"، "10:30 مساءً"، "10:30 PM"، أو "14:30" بنظام ٢٤ ساعة. مع suffixAnywhereInLine يُقبل «ص/م»
 * منفصلاً في أي موضع من السطر، لأن التعرف الضوئي قد يفصل اللاحقة عن الوقت.
 */
function timeIn(text: string, suffixAnywhereInLine: boolean): { hour: number; minute: number } | null {
  const lowered = text.toLowerCase();
  const match = /(\d{1,2})\s*[:：]\s*(\d{2})(?:\s*[:：]\s*\d{2})?\s*(ص|م|am|pm|a\.m\.|p\.m\.)?/.exec(lowered);
  if (!match) return null;
  let hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour > 23 || minute > 59) return null;
  let suffix = match[3] ?? '';
  if (!suffix && suffixAnywhereInLine) suffix = /(?:^|[\s(),])(ص|م|am|pm)(?=$|[\s(),.])/m.exec(lowered)?.[1] ?? '';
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
