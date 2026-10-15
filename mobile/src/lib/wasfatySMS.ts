/**
 * يتعرّف على رسائل «وصفتي» النصية الخاصة بتذكير إعادة صرف الوصفة (Models/WasfatySMSParser.swift).
 *
 * رسائل وصفتي الفعلية لا تذكر اسم الدواء ولا تاريخاً محدداً، فقط رمزاً مرجعياً للوصفة؛
 * لذا التعرّف هنا تنبيهي عام فقط، دون أي محاولة لربطها بدواء بعينه في جدول المريض.
 */

export interface RefillNotice {
  referenceCode: string | null;
}

/** يتعرّف على نص رسالة «حان موعد إعادة صرف الوصفة» من وصفتي؛ null إن لم يطابق النص هذا النمط. */
export function parseRefillNotice(text: string): RefillNotice | null {
  const normalized = text.trim();
  const isWasfaty = normalized.includes('وصفتي') || normalized.toLowerCase().includes('wasfaty');
  if (!isWasfaty || !normalized.includes('إعادة صرف')) return null;
  return { referenceCode: referenceCode(normalized) };
}

/** يستخرج أول رمز مرجعي يبدأ بحرف ويتبعه أرقام (مثل j8318851)، كما تصيغه وصفتي. */
function referenceCode(text: string): string | null {
  const match = /\b[a-zA-Z][0-9]{5,}\b/.exec(text);
  return match ? match[0] : null;
}

export const WASFATY_URL = 'https://ul.wasfaty.sa';
