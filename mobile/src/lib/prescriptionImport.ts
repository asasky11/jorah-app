import { isConfident, matches as catalogMatches, normalize, normalizedKey, type DrugMatch } from './drugCatalog';

/**
 * يحلل نص وصفة طبية مُلصقاً أو مستخرجاً من صورة (عبر OCR) سطراً سطراً، ويفرز منه الأدوية التي
 * يتعرّف عليها كتالوج جرعة بثقة؛ الأسطر الأخرى (التاريخ، اسم الطبيب، العيادة…) تُتجاهل تلقائياً
 * لأنها لا تطابق أي اسم تجاري معروف. منقول عن PrescriptionImportParser.swift في iOS.
 */

/** دواء مكتشف من سطر واحد في النص: الاسم المعتمد للحفظ، السطر الأصلي للمراجعة، وعدد مرات الاستخدام المقترح. */
export interface ExtractedMedication {
  id: string;
  rawLine: string;
  name: string;
  dosesPerDay: number;
  match: DrugMatch;
}

/** يحلل النص الكامل إلى قائمة أدوية مكتشفة، بلا تكرار لنفس المادة الفعالة. */
export function extractMedications(text: string): ExtractedMedication[] {
  const lines = text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => [...line].length >= 2);

  const results: ExtractedMedication[] = [];
  const seenIngredients = new Set<string>();
  lines.forEach((line, index) => {
    const match = catalogMatches(line, 1).find(isConfident);
    if (!match) return;
    const key = match.entry.latinIngredient.toLowerCase();
    if (seenIngredients.has(key)) return;
    seenIngredients.add(key);
    results.push({ id: `${index}-${key}`, rawLine: line, name: match.matchedBrand, dosesPerDay: frequency(line), match });
  });
  return results;
}

/**
 * عدد مرات الاستخدام اليومي من الصيغ الشائعة في الوصفات؛ مرة واحدة افتراضياً إن لم يُذكر غير ذلك.
 * تُحذف الفراغات قبل المطابقة حتى تتساوى «3 مرات» و«3مرات». الصيغ الإنجليزية («twice daily»،
 * «3 times») مضافة لأن قراءة الصور على أندرويد تلتقط النص اللاتيني أساساً.
 */
function frequency(line: string): number {
  const key = normalizedKey(line).replace(/\s+/g, '');
  if (containsAny(key, ['4مرات', 'اربعمرات', 'كل6ساعات', 'qid', '4times', 'fourtimes', 'every6hours'])) return 4;
  if (containsAny(key, ['3مرات', 'ثلاثمرات', 'كل8ساعات', 'tid', '3times', 'threetimes', 'every8hours'])) return 3;
  if (containsAny(key, ['مرتين', '2مرات', 'كل12ساعة', 'bid', 'twice', '2times', 'every12hours'])) return 2;
  return 1;
}

const containsAny = (key: string, needles: string[]) => needles.some((needle) => key.includes(needle));

export interface RecognizedDrug {
  /** الاسم التجاري من الكتالوج إن طابق بثقة، وإلا أول سطر مقروء كما هو. */
  name: string;
  /** التركيز المستخرج مثل «500 mg»، إن وُجد في السطر نفسه أو في سطر آخر على العبوة. */
  strength: string | null;
  /** هل طابق الكتالوج بثقة؟ */
  isFromCatalog: boolean;
}

/**
 * يستخرج الدواء من نص صورة العبوة (recognizePhoto في AddMedicationView.swift):
 * أول سطر يطابق الكتالوج بثقة يُعتمد، وإلا أول سطر غير فارغ.
 */
export function drugFromRecognizedText(text: string): RecognizedDrug | null {
  const lines = text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => [...line].length >= 3);
  if (!lines.length) return null;
  const matchedLine = lines.find((line) => catalogMatches(line, 1).some(isConfident));
  const candidate = matchedLine ?? lines[0];
  const best = catalogMatches(candidate, 1).find(isConfident);
  const strength = normalize(candidate).strength ?? lines.map((line) => normalize(line).strength).find((value) => value != null) ?? null;
  return { name: best?.matchedBrand ?? candidate, strength, isFromCatalog: Boolean(best) };
}
