import Constants from 'expo-constants';

import type { IconName } from '@/components/ui';

/** بند واحد في «ما الجديد» (Models/ReleaseNotes.swift). */
export interface ReleaseItem {
  id: string;
  icon: IconName;
  title: string;
  detail: string;
}

export interface ReleaseNote {
  headline: string;
  items: ReleaseItem[];
}

/** رقم الإصدار من app.json، ورقم البناء من إعدادات أندرويد إن وُجد. */
export function appVersion(): string {
  return Constants.expoConfig?.version ?? '1.0';
}

export function appBuild(): string {
  const code = Constants.expoConfig?.android?.versionCode;
  return code ? String(code) : '1';
}

/** مفتاح البناء الحالي (الإصدار + رقم البناء). */
export function currentBuildKey(): string {
  return `${appVersion()} (${appBuild()})`;
}

export function versionText(): string {
  return `الإصدار ${appVersion()} (${appBuild()})`;
}

/** ملاحظات هذا الإصدار. تُحدَّث مع كل رفع جديد. */
export const currentReleaseNote: ReleaseNote = {
  headline: 'تحديثات جديدة في جرعة',
  items: [
    { id: 'medicalID', icon: 'id-card', title: 'بطاقة التعريف الطبية', detail: 'الاسم وفصيلة الدم والأمراض والأدوية ورقم الطوارئ ورمز QR، للمشاركة والطباعة. من «ملفي» وزر «بطاقتي» في شاشة المريض.' },
    { id: 'health', icon: 'watch', title: 'صحتي والساعة الذكية', detail: 'النبض والأكسجين وتخطيط القلب والنوم والانتباه الذهني، مع حفظ سجل ٩٠ يوماً ومشاركة اختيارية مع شركاء الرعاية.' },
    { id: 'drugLookup', icon: 'sparkles', title: 'التعرف الذكي على الدواء', detail: 'اكتب الاسم التجاري كما على العبوة ويتعرف التطبيق على المادة الفعالة وفئتها.' },
    { id: 'assessments', icon: 'checkbox', title: 'التقييمات الصحية', detail: 'اختبار خطر ما قبل السكري من وزارة الصحة بنقاط لكل إجابة وسجل للنتائج.' },
    { id: 'water', icon: 'water', title: 'تذكير شرب الماء', detail: 'تذكيرات موزّعة على يومك مع رسائل توعية. فعّلها من الإعدادات.' },
    { id: 'tones', icon: 'volume-high', title: 'نغمات التنبيه', detail: 'ثلاث نغمات هادئة وتنبيه منطوق بالعربية يقرأ التذكير عندما يكون التطبيق مفتوحاً.' },
    { id: 'partners', icon: 'people', title: 'شركاء الرعاية', detail: 'إشعار فوري عندما يقبل قريبك الدعوة، ومزامنة الإعدادات مع حسابك على أي جهاز.' },
  ],
};
