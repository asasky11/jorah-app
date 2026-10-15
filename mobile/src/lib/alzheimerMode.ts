import { useStore } from './store';

/**
 * هل وضع رعاية الزهايمر الميسّر مفعّل في الملف الطبي؟
 * في iOS يبدّل ContentView الجذر كله؛ هنا تعرض الشاشة الرئيسية محتوى الزهايمر بدلاً من الواجهة العادية.
 */
export function useAlzheimerMode(): boolean {
  const { snapshot } = useStore();
  return Boolean(snapshot.profile?.isAlzheimerModeEnabled);
}

/** الأرقام فقط (مع «+»)، مع تحويل الأرقام العربية إلى غربية، كما في PhoneDialer.normalizedDigits. */
export function normalizedPhoneDigits(phone: string): string {
  return phone
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[^0-9+]/g, '');
}

/** الصيغة المؤنثة لوصف الحبة في وضع الزهايمر: «حبة الصباح (الصفراء)» (PillColor.feminineTitle). */
export const feminineColorTitles: Record<string, string> = {
  white: 'البيضاء',
  yellow: 'الصفراء',
  blue: 'الزرقاء',
  red: 'الحمراء',
  green: 'الخضراء',
  orange: 'البرتقالية',
  pink: 'الوردية',
};

/** نصيحة مبسطة للمريض حسب تعليمات التناول (DrugCatalog.patientTip بدون كتالوج الأدوية). */
export function patientTip(instruction: string | undefined): string {
  switch (instruction) {
    case 'withFood':
      return 'خذها مع الأكل مباشرة.';
    case 'beforeFood':
      return 'خذها قبل الأكل بنصف ساعة.';
    case 'emptyStomach':
      return 'خذها على معدة فارغة قبل الإفطار.';
    case 'beforeSleep':
      return 'خذها قبل النوم مباشرة مع كوب ماء.';
    default:
      return 'خذها مع كوب ماء كامل.';
  }
}
