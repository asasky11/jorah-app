/** مدة التنبيه المسبق قبل الموعد (ReminderLeadTime في iOS). */
export type ReminderLeadTime = 'none' | 'oneHour' | 'twoHours' | 'oneDay';

export const leadTimeOptions: ReminderLeadTime[] = ['none', 'oneHour', 'twoHours', 'oneDay'];

export const leadTimeTitles: Record<ReminderLeadTime, string> = {
  none: 'بدون',
  oneHour: 'قبل ساعة',
  twoHours: 'قبل ساعتين',
  oneDay: 'قبل يوم',
};

/** المدة بالثواني كما تُحفظ في اللقطة؛ undefined تعني بدون تنبيه. */
export function leadTimeSeconds(option: ReminderLeadTime): number | undefined {
  switch (option) {
    case 'none': return undefined;
    case 'oneHour': return 60 * 60;
    case 'twoHours': return 2 * 60 * 60;
    case 'oneDay': return 24 * 60 * 60;
  }
}

/** الخيار المطابق لمدة محفوظة؛ المدد غير المعروفة تُعامل كـ«قبل ساعتين». */
export function matchingLeadTime(seconds: number | undefined | null): ReminderLeadTime {
  if (seconds == null) return 'none';
  return leadTimeOptions.find((option) => leadTimeSeconds(option) === seconds) ?? 'twoHours';
}
