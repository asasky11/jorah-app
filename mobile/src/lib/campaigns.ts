import AsyncStorage from '@react-native-async-storage/async-storage';
import { useCallback, useEffect, useState } from 'react';

import type { IconName } from '@/components/ui';

/** مطابق لـ AwarenessCampaign.swift: مناسبة توعوية صحية سنوية بثيمها اللوني ورسالتها. */

export interface DayOfYear {
  month: number;
  day: number;
}

export interface AwarenessCampaign {
  id: string;
  title: string;
  /** جملة الإعلان القصيرة. */
  headline: string;
  /** شرح من جملتين أو ثلاث. */
  message: string;
  /** خطوة عملية واحدة يستطيع المستخدم فعلها. */
  tip: string;
  /** نوع الفحص المقترح إن وُجد، يُستخدم في زر «أضف موعد فحص». */
  suggestedCheckup: string | null;
  icon: IconName;
  accent: string;
  secondary: string;
  start: DayOfYear;
  end: DayOfYear;
  learnMoreURL: string | null;
}

export const awarenessCampaigns: AwarenessCampaign[] = [
  {
    id: 'kidney',
    title: 'اليوم العالمي للكلى',
    headline: 'كليتاك تعملان بصمت؛ افحصهما قبل أن تشتكيا.',
    message:
      'يُحتفى باليوم العالمي للكلى في الخميس الثاني من مارس. مرضى السكري والضغط هم الأكثر عرضة لأمراض الكلى، وفحص بسيط للدم والبول يكشفها مبكراً.',
    tip: 'اشرب الماء بانتظام وتجنّب مسكّنات الالتهاب دون استشارة.',
    suggestedCheckup: 'فحص وظائف الكلى',
    icon: 'flask',
    accent: '#D97B29',
    secondary: '#F2B36B',
    start: { month: 3, day: 1 },
    end: { month: 3, day: 14 },
    learnMoreURL: 'https://www.worldkidneyday.org',
  },
  {
    id: 'hypertension',
    title: 'اليوم العالمي لارتفاع ضغط الدم',
    headline: 'اعرف أرقامك: قِس ضغطك اليوم.',
    message:
      'يصادف ١٧ مايو اليوم العالمي لارتفاع ضغط الدم. نصف المصابين لا يعرفون أنهم مصابون، والقياس المنتظم هو أول خطوات الحماية للقلب والكلى والدماغ.',
    tip: 'قلّل الملح، وقِس ضغطك في وقت ثابت وسجّله.',
    suggestedCheckup: 'قياس ضغط الدم',
    icon: 'pulse',
    accent: '#C8102E',
    secondary: '#E8637A',
    start: { month: 5, day: 10 },
    end: { month: 5, day: 17 },
    learnMoreURL: 'https://www.who.int/ar/news-room/fact-sheets/detail/hypertension',
  },
  {
    id: 'alzheimer',
    title: 'الشهر العالمي للزهايمر',
    headline: 'تذكّرهم كما كانوا يتذكروننا.',
    message:
      'سبتمبر هو الشهر العالمي للتوعية بالزهايمر، و٢١ سبتمبر يومه العالمي. التشخيص المبكر والروتين الثابت والتذكير المنتظم بالدواء يحافظون على جودة حياة المريض وأسرته.',
    tip: 'فعّل وضع رعاية الزهايمر لمن يحتاجه، واربط حسابه بشريك رعاية.',
    suggestedCheckup: 'تقييم الذاكرة',
    icon: 'extension-puzzle',
    accent: '#7B3F9E',
    secondary: '#B388D1',
    start: { month: 9, day: 1 },
    end: { month: 9, day: 21 },
    learnMoreURL: 'https://www.alzint.org/world-alzheimers-month/',
  },
  {
    id: 'heart',
    title: 'اليوم العالمي للقلب',
    headline: 'قلبك يستحق ٣٠ دقيقة مشي يومياً.',
    message:
      'يصادف ٢٩ سبتمبر اليوم العالمي للقلب. أمراض القلب هي السبب الأول للوفاة عالمياً، ومعظمها يمكن تجنبه بالتزام الدواء والحركة والإقلاع عن التدخين.',
    tip: 'لا تؤخر جرعة أدوية القلب، وامشِ نصف ساعة يومياً.',
    suggestedCheckup: 'فحص القلب والكوليسترول',
    icon: 'heart',
    accent: '#E63946',
    secondary: '#F28B94',
    start: { month: 9, day: 22 },
    end: { month: 9, day: 30 },
    learnMoreURL: 'https://world-heart-federation.org/world-heart-day/',
  },
  {
    id: 'breastCancer',
    title: 'شهر التوعية بسرطان الثدي',
    headline: 'الكشف المبكر ينقذ الحياة.',
    message:
      'أكتوبر هو الشهر الوردي للتوعية بسرطان الثدي. اكتشافه في مراحله الأولى يرفع نسب الشفاء إلى أكثر من ٩٠٪، والفحص الذاتي الشهري وتصوير الماموغرام بعد الأربعين هما مفتاح ذلك.',
    tip: 'خصصي يوماً ثابتاً كل شهر للفحص الذاتي، وذكّري من تحبين.',
    suggestedCheckup: 'تصوير الماموغرام',
    icon: 'ribbon',
    accent: '#E75480',
    secondary: '#F7A8C4',
    start: { month: 10, day: 1 },
    end: { month: 10, day: 31 },
    learnMoreURL: 'https://www.who.int/ar/news-room/fact-sheets/detail/breast-cancer',
  },
  {
    id: 'diabetes',
    title: 'اليوم العالمي للسكري',
    headline: 'الدائرة الزرقاء: معاً نواجه السكري.',
    message:
      'يصادف ١٤ نوفمبر اليوم العالمي للسكري. الالتزام بمواعيد الجرعات وفحص السكر المنتظم يقيان من مضاعفات العين والكلى والأعصاب، ونصف المصابين لم يُشخَّصوا بعد.',
    tip: 'افحص السكر التراكمي كل ٣ أشهر، ولا تتخطّ جرعة.',
    suggestedCheckup: 'فحص السكر التراكمي',
    icon: 'water',
    accent: '#0072CE',
    secondary: '#6FB1E8',
    start: { month: 11, day: 1 },
    end: { month: 11, day: 14 },
    learnMoreURL: 'https://worlddiabetesday.org',
  },
];

/** هل المناسبة قائمة في هذا التاريخ؟ (الفترة ضمن السنة نفسها دون عبور رأس السنة). */
export function isCampaignActive(campaign: AwarenessCampaign, date = new Date()): boolean {
  const current = (date.getMonth() + 1) * 100 + date.getDate();
  return current >= campaign.start.month * 100 + campaign.start.day && current <= campaign.end.month * 100 + campaign.end.day;
}

/** المناسبة القائمة اليوم إن وُجدت. */
export function activeCampaign(date = new Date()): AwarenessCampaign | undefined {
  return awarenessCampaigns.find((campaign) => isCampaignActive(campaign, date));
}

/** مفتاح فريد للمناسبة في سنة معيّنة، لتذكّر ما أُعلن أو أُخفي. */
export function campaignYearKey(campaign: AwarenessCampaign, date = new Date()): string {
  return `${campaign.id}-${date.getFullYear()}`;
}

const announcedKey = (owner: string) => `jorah.campaign.announced.${owner}`;
const dismissedKey = (owner: string) => `jorah.campaign.dismissed.${owner}`;

/**
 * حالة المناسبة القائمة للمالك الحالي: هل أُعلنت هذه السنة (النافذة الوسطية تظهر مرة واحدة)،
 * وهل أخفى المستخدم بطاقتها هذه السنة. تُحفظ في AsyncStorage كما في AppStorage في iOS.
 */
export function useActiveCampaign(owner: string | null, enabled = true) {
  const campaign = enabled ? activeCampaign() : undefined;
  const yearKey = campaign ? campaignYearKey(campaign) : null;
  /** الحالة المحمّلة لمالك محدد؛ لا تُعتبر محمّلة إلا إذا طابق مالكها المالك الحالي. */
  const [state, setState] = useState<{ owner: string; announced: string | null; dismissed: string | null } | null>(null);
  const loaded = state !== null && state.owner === owner;
  const announced = loaded ? state.announced : null;
  const dismissed = loaded ? state.dismissed : null;

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    (async () => {
      const [a, d] = await Promise.all([AsyncStorage.getItem(announcedKey(owner)), AsyncStorage.getItem(dismissedKey(owner))]);
      if (cancelled) return;
      setState({ owner, announced: a, dismissed: d });
    })();
    return () => {
      cancelled = true;
    };
  }, [owner]);

  const markAnnounced = useCallback(() => {
    if (!owner || !yearKey) return;
    setState((s) => (s && s.owner === owner ? { ...s, announced: yearKey } : s));
    AsyncStorage.setItem(announcedKey(owner), yearKey);
  }, [owner, yearKey]);

  const dismiss = useCallback(() => {
    if (!owner || !yearKey) return;
    setState((s) => (s && s.owner === owner ? { ...s, dismissed: yearKey } : s));
    AsyncStorage.setItem(dismissedKey(owner), yearKey);
  }, [owner, yearKey]);

  return {
    campaign,
    /** يُعرض الإعلان الوسطي مرة واحدة في السنة لكل مناسبة. */
    shouldAnnounce: Boolean(campaign && loaded && announced !== yearKey),
    /** تُعرض البطاقة ما لم يخفها المستخدم هذه السنة. */
    showsBanner: Boolean(campaign && loaded && dismissed !== yearKey),
    markAnnounced,
    dismiss,
  };
}
