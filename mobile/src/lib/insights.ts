import { dosageFormOf, dosageFormSpecs } from './dosageForm';
import AsyncStorage from '@react-native-async-storage/async-storage';
import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Notifications from 'expo-notifications';
import { useCallback, useEffect, useMemo, useSyncExternalStore } from 'react';
import { Platform } from 'react-native';

import type { IconName } from '@/components/ui';
import {
  dayPeriod,
  isLowStock,
  periodTitles,
  type Caregiver,
  type DayPeriod,
  type MedicalProfile,
  type MedicationInfo,
  type ReminderItem,
  type SafeZone,
  type ZoneEvent,
} from './model';
import { useStore } from './store';
import { logAgent } from './agentSupervisor';
import { routeNotification } from './notificationAgent';

/**
 * مساعد الرعاية الذكي (InsightsAgent.swift): يحلّل البيانات على الجهاز فقط ويستخرج أنماطاً ونصائح،
 * دون إرسال أي بيانات. الحالة المحلية (الأنماط المخفية، التعديلات المعتمدة، الرسائل، آخر إشعار)
 * تُحفظ في AsyncStorage بمفتاح المالك الحالي.
 */

// MARK: - الأنواع

export type InsightSeverity = 'info' | 'attention' | 'urgent';

export type InsightAction =
  | { kind: 'shiftMedication'; name: string; minutes: number }
  | { kind: 'widenSafeZone'; byMeters: number }
  | { kind: 'enableCaregiverLateAlerts' }
  | { kind: 'refill'; name: string };

/** نمط سلوكي مكتشف مع شرحه والتعديل المقترح. */
export interface BehaviorInsight {
  /** مفتاح ثابت يسمح بإخفاء النمط مؤقتاً بعد الاطلاع عليه. */
  id: string;
  icon: IconName;
  severity: InsightSeverity;
  title: string;
  detail: string;
  suggestion: string;
  action: InsightAction | null;
  actionTitle: string | null;
}

/** نصيحة بسيطة لمقدم الرعاية لتحسين يوم المريض. */
export interface CareTip {
  id: string;
  icon: IconName;
  category: string;
  title: string;
  text: string;
}

/** نتيجة التحليل الكاملة لفترة معيّنة. */
export interface InsightsReport {
  periodDays: number;
  dosesAnalyzed: number;
  adherenceLast7: number | null;
  adherencePrevious7: number | null;
  exitsCount: number;
  insights: BehaviorInsight[];
  tips: CareTip[];
}

/** رسالة من المساعد تُحفظ داخل التطبيق (وتُرسل كإشعار نظامي أيضاً). */
export interface AgentMessage {
  id: string;
  /** ISO 8601 */
  date: string;
  kind: 'insight' | 'change' | 'status';
  title: string;
  body: string;
}

export const agentMessageIcon: Record<AgentMessage['kind'], IconName> = {
  insight: 'chatbubble-ellipses',
  change: 'sync',
  status: 'bar-chart',
};

export const severityRank: Record<InsightSeverity, number> = { urgent: 3, attention: 2, info: 1 };

const periodIcons: Record<DayPeriod, IconName> = {
  morning: 'partly-sunny-outline',
  afternoon: 'sunny',
  evening: 'partly-sunny',
  night: 'moon',
};

// MARK: - مكتبة النصائح

/** مكتبة نصائح بسيطة ومجرّبة في رعاية مرضى الزهايمر (CareTip.library في iOS). */
export const careTipLibrary: CareTip[] = [
  { id: 'routine', icon: 'calendar', category: 'الروتين', title: 'روتين ثابت كل يوم', text: 'الاستيقاظ والوجبات والأدوية والنوم في الأوقات نفسها تقلل الارتباك والقلق. التغييرات المفاجئة تربك المريض أكثر مما نتوقع.' },
  { id: 'anchor', icon: 'link', category: 'الأدوية', title: 'اربط الدواء بعادة', text: 'ضع الدواء بجانب كوب الشاي الصباحي أو على طاولة العشاء. العادة المرئية أقوى من أي تنبيه.' },
  { id: 'sundowning', icon: 'partly-sunny', category: 'المساء', title: 'مساء هادئ يقلل توتر الغروب', text: 'بعد العصر: أضواء دافئة، ضوضاء أقل، ولا نقاشات مرهقة. قيلولة قصيرة بعد الظهر لا تتجاوز ٣٠ دقيقة تساعد على مساء أهدأ.' },
  { id: 'light', icon: 'sunny', category: 'النوم', title: 'ضوء الصباح ينظّم النوم', text: '١٥ دقيقة في ضوء النهار صباحاً تضبط ساعة الجسم وتحسّن النوم ليلاً وتقلل التجوال الليلي.' },
  { id: 'water', icon: 'water', category: 'التغذية', title: 'كوب ماء مع كل جرعة', text: 'الجفاف يزيد التشوش ويُضعف الذاكرة. اجعل الماء جزءاً من روتين الدواء، وقدّم الفواكه الغنية بالماء.' },
  { id: 'choices', icon: 'hand-left', category: 'التواصل', title: 'خياران فقط', text: 'بدل «ماذا تريد أن تلبس؟» قل «الأزرق أم الأبيض؟». الخيارات القليلة تمنح المريض شعوراً بالاستقلال دون إرباك.' },
  { id: 'memory', icon: 'images', category: 'الذاكرة', title: 'دقائق مع الصور القديمة', text: 'تصفّح صور العائلة والأماكن القديمة معاً يومياً. الذكريات البعيدة تبقى أطول، واستحضارها يبعث الطمأنينة.' },
  { id: 'music', icon: 'musical-notes', category: 'النشاط', title: 'موسيقى أو أناشيد مألوفة', text: 'الألحان التي يحبها المريض من شبابه تهدّئه وتحسّن مزاجه، خاصة وقت الاستحمام أو قبل النوم.' },
  { id: 'wandering', icon: 'walk', category: 'الأمان', title: 'نزهة يومية في وقت ثابت', text: 'المشي اليومي بصحبة أحد يقلل التجوال غير المقصود. ضع في جيب المريض بطاقة باسمه ورقم مقدم الرعاية.' },
  { id: 'labels', icon: 'pricetag', category: 'البيئة', title: 'لافتات بسيطة في البيت', text: 'صور أو كلمات كبيرة على أبواب الحمام والمطبخ وأدراج الملابس تقلل الإحباط وتحافظ على الاستقلالية.' },
  { id: 'patience', icon: 'heart', category: 'التواصل', title: 'لا تصحّح، طمئن', text: 'إذا أخطأ المريض في اسم أو تاريخ فلا تجادله؛ انتقل بلطف إلى موضوع آخر. الجدال يزيد القلق ولا يصحح الذاكرة.' },
  { id: 'selfcare', icon: 'person-circle', category: 'مقدم الرعاية', title: 'اعتنِ بنفسك أيضاً', text: 'راحتك جزء من رعاية المريض. اطلب من شريك رعاية أن يتناوب معك ساعات أسبوعياً، واستخدم مشاركة الجدول في جرعة.' },
];

// MARK: - التحليل

export interface AnalysisInput {
  items: ReminderItem[];
  medications: MedicationInfo[];
  caregivers: Caregiver[];
  safeZone?: SafeZone | null;
  /** أحداث النطاق الآمن (إن وُجدت محلياً). */
  zoneEvents?: ZoneEvent[];
  profile?: MedicalProfile | null;
  /** الأنماط المخفية: المعرّف ← تاريخ الإخفاء ISO. */
  dismissed?: Record<string, string>;
  now?: Date;
  periodDays?: number;
}

const DAY_MS = 86400000;
const DISMISS_MS = 7 * DAY_MS;
const NOTIFY_COOLDOWN_MS = 24 * 60 * 60 * 1000;

/** التأخر بالدقائق عن الموعد المحدد لجرعة متناولة (ReminderItem.delayMinutes في iOS). */
export function delayMinutes(item: ReminderItem): number | null {
  if (item.status !== 'taken' || !item.completedAt) return null;
  return (new Date(item.completedAt).getTime() - new Date(item.time).getTime()) / 60000;
}

const percent = (value: number) => `${Math.round(value * 100)}٪`;

function isDismissed(dismissed: Record<string, string>, id: string, now: Date): boolean {
  const date = dismissed[id];
  if (!date) return false;
  return now.getTime() - new Date(date).getTime() < DISMISS_MS;
}

/** نسبة الالتزام ضمن نافذة زمنية (الجرعات المحسومة فقط). */
export function adherenceBetween(doses: ReminderItem[], start: Date, end: Date): number | null {
  const window = doses.filter((d) => {
    const t = new Date(d.time).getTime();
    return t >= start.getTime() && t < end.getTime() && d.status !== 'pending';
  });
  if (!window.length) return null;
  return window.filter((d) => d.status === 'taken').length / window.length;
}

function groupBy<T, K extends string>(list: T[], key: (item: T) => K): Map<K, T[]> {
  const map = new Map<K, T[]>();
  for (const item of list) {
    const k = key(item);
    const bucket = map.get(k);
    if (bucket) bucket.push(item);
    else map.set(k, [item]);
  }
  return map;
}

/** تأخر متكرر في تناول دواء معيّن عن موعده. */
function delayInsights(doses: ReminderItem[]): BehaviorInsight[] {
  const grouped = groupBy(doses.filter((d) => delayMinutes(d) !== null), (d) => d.title);
  const result: BehaviorInsight[] = [];
  for (const [name, items] of grouped) {
    if (items.length < 3) continue;
    const delays = items.map((d) => delayMinutes(d) as number).sort((a, b) => a - b);
    const median = delays[Math.floor(delays.length / 2)];
    if (median < 20) continue;
    const shift = Math.round(median / 15) * 15;
    result.push({
      id: `delay.${name}`,
      icon: 'time',
      severity: median >= 45 ? 'attention' : 'info',
      title: `${name} يُؤخذ متأخراً عادةً`,
      detail: `في ${items.length} جرعات كان التأخر الوسيط نحو ${Math.trunc(median)} دقيقة عن الموعد المحدد.`,
      suggestion: `الأرجح أن الموعد الحالي لا يوافق روتين المريض. نقل الجرعة ${shift} دقيقة يجعلها في وقتها الطبيعي ويقلل التنبيهات المزعجة.`,
      action: { kind: 'shiftMedication', name, minutes: shift },
      actionTitle: `نقل الجرعات القادمة ${shift} دقيقة`,
    });
  }
  return result;
}

/** جرعات تُفوَّت في فترة معيّنة من اليوم (مثل المساء). */
function missedByPeriodInsights(doses: ReminderItem[], caregivers: Caregiver[], now: Date): BehaviorInsight[] {
  const hourAgo = now.getTime() - 3600000;
  const settled = doses.filter((d) => d.status !== 'pending' || new Date(d.time).getTime() < hourAgo);
  const byPeriod = groupBy(settled, (d) => dayPeriod(new Date(d.time)));
  const result: BehaviorInsight[] = [];
  for (const [period, items] of byPeriod) {
    const missed = items.filter((d) => d.status === 'skipped' || d.status === 'pending').length;
    if (items.length < 4 || missed / items.length < 0.4) continue;
    const lateAlertsEnabled = caregivers.some((c) => c.status === 'active' && c.notifications?.doseLate);
    const eveningHint =
      period === 'evening' || period === 'night'
        ? ' فترة المساء صعبة على كثير من مرضى الزهايمر (ما يُعرف بتوتر الغروب)، فاربط الجرعة بوجبة العشاء أو بروتين ثابت كالشاي، وخفّف الضوضاء والأضواء القوية قبلها.'
        : ' اربط الجرعة بعادة ثابتة في هذه الفترة (الإفطار أو الصلاة) ليتذكرها المريض دون جهد.';
    result.push({
      id: `missed.${period}`,
      icon: periodIcons[period],
      severity: 'attention',
      title: `جرعات ${periodTitles[period]} تُفوَّت كثيراً`,
      detail: `فاتت ${missed} من ${items.length} جرعات في ${periodTitles[period]} خلال الفترة المحلّلة.`,
      suggestion: 'اجعل التنبيه يصل إلى مقدم الرعاية عند تأخر الجرعة ليتصل أو يذكّر بلطف.' + eveningHint,
      action: lateAlertsEnabled ? null : { kind: 'enableCaregiverLateAlerts' },
      actionTitle: lateAlertsEnabled ? null : 'تفعيل تنبيه التأخر لمقدمي الرعاية',
    });
  }
  return result;
}

/** تأجيل متكرر يدل على صعوبة في التفاعل مع التنبيه. */
function snoozeInsights(doses: ReminderItem[]): BehaviorInsight[] {
  const totalSnoozes = doses.reduce((sum, d) => sum + (d.snoozeCount ?? 0), 0);
  if (doses.length < 5 || totalSnoozes < 3) return [];
  return [
    {
      id: 'snooze.frequent',
      icon: 'refresh-circle',
      severity: 'info',
      title: 'التأجيل متكرر',
      detail: `أُجّلت الجرعات ${totalSnoozes} مرات في ${doses.length} جرعة.`,
      suggestion: 'التأجيل المتكرر يعني غالباً أن التنبيه يأتي في وقت مشغول أو أن الأزرار صغيرة. جرّب تقديم الموعد أو تفعيل وضع الرعاية الميسّر بأزراره الكبيرة.',
      action: null,
      actionTitle: null,
    },
  ];
}

/** مخزون قارب على النفاد. */
function stockInsights(medications: MedicationInfo[]): BehaviorInsight[] {
  return medications.filter(isLowStock).map((info) => {
    const out = info.remainingCount <= 0;
    return {
      id: `stock.${info.name}`,
      icon: 'cube',
      severity: out ? 'urgent' : 'attention',
      title: out ? `نفدت علبة ${info.name}` : `علبة ${info.name} تقارب النفاد`,
      detail: `المتبقي ${info.remainingCount} من ${info.packageSize} ${dosageFormSpecs[dosageFormOf(info)].packageUnit}.`,
      suggestion: 'اطلب العلبة قبل النفاد بيومين على الأقل؛ انقطاع الدواء يربك روتين المريض أكثر من أي شيء.',
      action: { kind: 'refill', name: info.name },
      actionTitle: 'تأكيد إعادة التعبئة',
    };
  });
}

/** أنماط الخروج من النطاق الآمن. */
function safeZoneInsights(zoneEvents: ZoneEvent[], zone: SafeZone | null | undefined, now: Date): BehaviorInsight[] {
  const windowStart = now.getTime() - 14 * DAY_MS;
  const events = zoneEvents
    .filter((e) => new Date(e.date).getTime() >= windowStart)
    .sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());
  const exits = events.filter((e) => e.kind === 'exit');
  if (!exits.length) return [];

  // خروج قصير يعقبه عودة خلال ٢٠ دقيقة يُعدّ نزهة قصيرة لا ضياعاً.
  let shortTrips = 0;
  for (const exit of exits) {
    const exitAt = new Date(exit.date).getTime();
    const back = events.find((e) => e.kind === 'returned' && new Date(e.date).getTime() > exitAt);
    if (back && new Date(back.date).getTime() - exitAt <= 20 * 60000) shortTrips += 1;
  }

  const periods = groupBy(exits, (e) => dayPeriod(new Date(e.date)));
  let topPeriod: DayPeriod | null = null;
  for (const [period, list] of periods) {
    if (!topPeriod || list.length > (periods.get(topPeriod)?.length ?? 0)) topPeriod = period;
  }

  if (exits.length >= 2 && shortTrips === exits.length && zone) {
    return [
      {
        id: 'zone.shortTrips',
        icon: 'walk',
        severity: 'info',
        title: 'خروج قصير ومتكرر',
        detail: `${exits.length} خروجات عاد بعدها خلال دقائق؛ يبدو أنها نزهات قصيرة حول المنزل.`,
        suggestion: 'توسيع النطاق ١٠٠ متر يمنع التنبيهات غير الضرورية مع بقاء الحماية. والنزهة اليومية نفسها مفيدة: اقترح وقتاً ثابتاً لها بصحبة أحد.',
        action: { kind: 'widenSafeZone', byMeters: 100 },
        actionTitle: `توسيع النطاق إلى ${Math.trunc(zone.radius + 100)} م`,
      },
    ];
  }
  const periodText = topPeriod ? ` غالباً في ${periodTitles[topPeriod]}` : '';
  return [
    {
      id: 'zone.exits',
      icon: 'location',
      severity: exits.length >= 3 ? 'urgent' : 'attention',
      title: `خرج من النطاق الآمن ${exits.length} مرات`,
      detail: `رُصد خروج من النطاق${periodText} خلال آخر أسبوعين.`,
      suggestion: 'التجوال يزداد مع القلق أو الملل. جرّب نشاطاً هادئاً في ذلك الوقت، وثبّت صورة واسم مقدم الرعاية ورقمه في جيب المريض، وتأكد أن زر «طريقي إلى البيت» يعمل بعنوان صحيح.',
      action: null,
      actionTitle: null,
    },
  ];
}

/** ثلاث نصائح يومية: واحدة سياقية حسب الأنماط، والبقية تتبدل مع اليوم. */
function dailyTips(insights: BehaviorInsight[], now: Date): CareTip[] {
  const selected: CareTip[] = [];
  const ids = insights.map((i) => i.id);
  const pick = (id: string) => {
    const tip = careTipLibrary.find((t) => t.id === id);
    if (tip && !selected.includes(tip)) selected.push(tip);
  };
  if (ids.some((id) => id.startsWith('missed.evening') || id.startsWith('missed.night'))) pick('sundowning');
  if (ids.some((id) => id.startsWith('zone.'))) pick('wandering');
  if (ids.some((id) => id.startsWith('delay.'))) pick('anchor');

  const yearStart = new Date(now.getFullYear(), 0, 0);
  const dayIndex = Math.floor((now.getTime() - yearStart.getTime()) / DAY_MS);
  const rotation = careTipLibrary.filter((tip) => !selected.includes(tip));
  let offset = 0;
  while (selected.length < 3 && offset < rotation.length) {
    selected.push(rotation[(dayIndex + offset) % rotation.length]);
    offset += 1;
  }
  return selected;
}

/** التحليل الكامل (InsightsAgent.analyze في iOS). */
export function analyzeInsights(input: AnalysisInput): InsightsReport {
  const now = input.now ?? new Date();
  const periodDays = input.periodDays ?? 14;
  const dismissed = input.dismissed ?? {};
  const zoneEvents = input.zoneEvents ?? [];
  const windowStart = new Date(now.getTime() - periodDays * DAY_MS);
  const doses = input.items.filter((item) => {
    const t = new Date(item.time).getTime();
    return item.type === 'medication' && t >= windowStart.getTime() && t <= now.getTime();
  });

  const insights: BehaviorInsight[] = [
    ...delayInsights(doses),
    ...missedByPeriodInsights(doses, input.caregivers, now),
    ...snoozeInsights(doses),
    ...stockInsights(input.medications),
    ...safeZoneInsights(zoneEvents, input.safeZone, now),
  ];

  const weekAgo = new Date(now.getTime() - 7 * DAY_MS);
  const last7 = adherenceBetween(doses, weekAgo, now);
  const previous7 = adherenceBetween(doses, windowStart, weekAgo);
  if (last7 !== null && previous7 !== null) {
    if (last7 - previous7 >= 0.15) {
      insights.push({
        id: 'trend.up',
        icon: 'trending-up',
        severity: 'info',
        title: 'الالتزام يتحسن',
        detail: `نسبة الالتزام هذا الأسبوع ${percent(last7)} مقابل ${percent(previous7)} الأسبوع الماضي.`,
        suggestion: 'استمر على الروتين نفسه، وأخبر المريض بإنجازه؛ التشجيع يرسّخ العادة.',
        action: null,
        actionTitle: null,
      });
    } else if (previous7 - last7 >= 0.15) {
      insights.push({
        id: 'trend.down',
        icon: 'trending-down',
        severity: 'attention',
        title: 'الالتزام يتراجع',
        detail: `انخفضت نسبة الالتزام من ${percent(previous7)} إلى ${percent(last7)} خلال أسبوع.`,
        suggestion: 'راجع ما تغيّر في الروتين (نوم، زيارات، تغيّر مكان الدواء) وأعد الأدوية إلى مكان ثابت ومرئي.',
        action: null,
        actionTitle: null,
      });
    }
  }

  const visible = insights.filter((i) => !isDismissed(dismissed, i.id, now)).sort((a, b) => severityRank[b.severity] - severityRank[a.severity]);

  return {
    periodDays,
    dosesAnalyzed: doses.length,
    adherenceLast7: last7,
    adherencePrevious7: previous7,
    exitsCount: zoneEvents.filter((e) => e.kind === 'exit' && new Date(e.date).getTime() >= windowStart.getTime()).length,
    insights: visible,
    tips: dailyTips(insights, now),
  };
}

/** الالتزام اليومي الإجمالي لكل الأدوية خلال آخر أيام (للرسم الأسبوعي). */
export interface DailyAdherencePoint {
  day: Date;
  taken: number;
  due: number;
}

export function weeklyAdherence(items: ReminderItem[], days = 7, now = new Date()): DailyAdherencePoint[] {
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const result: DailyAdherencePoint[] = [];
  for (let offset = days - 1; offset >= 0; offset--) {
    const day = new Date(today);
    day.setDate(today.getDate() - offset);
    const next = new Date(day);
    next.setDate(day.getDate() + 1);
    const doses = items.filter((item) => {
      const t = new Date(item.time).getTime();
      return item.type === 'medication' && t >= day.getTime() && t < next.getTime() && t <= now.getTime();
    });
    result.push({ day, taken: doses.filter((d) => d.status === 'taken').length, due: doses.length });
  }
  return result;
}

/** الملخص الأسبوعي النصي (كما في إشعار «ملخص الحالة» في iOS). */
export function weeklySummaryText(report: InsightsReport, totalDosesToday: number): string {
  let status = `اليوم ${totalDosesToday} جرعات`;
  if (report.adherenceLast7 !== null) status += `، والتزام الأسبوع ${Math.round(report.adherenceLast7 * 100)}٪`;
  status += report.insights.length === 0 ? '. لا ملاحظات لديّ، يوماً هانئاً.' : `. لديّ ${report.insights.length} ملاحظات في مساعد الرعاية.`;
  return status;
}

// MARK: - الحالة المحلية

interface InsightsState {
  dismissed: Record<string, string>;
  applied: string[];
  messages: AgentMessage[];
  notified: Record<string, string>;
  viewedAt: string | null;
}

const emptyState = (): InsightsState => ({ dismissed: {}, applied: [], messages: [], notified: {}, viewedAt: null });
const stateKey = (owner: string) => `jorah.insights.${owner}`;
/** مفتاح اختياري يكتبه مراقب النطاق الآمن إن وُجد؛ غيابه يعني لا أحداث. */
const zoneEventsKey = (owner: string) => `jorah.safeZoneEvents.${owner}`;

/** مخزن صغير مشترك بين كل نسخ الخطاف (شاشة التنبيهات، المساعد، بطاقة الرئيسية). */
const cache = new Map<string, InsightsState>();
const loadedOwners = new Set<string>();
const zoneCache = new Map<string, ZoneEvent[]>();
const listeners = new Set<() => void>();
let version = 0;

function emit() {
  version += 1;
  listeners.forEach((l) => l());
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

async function loadState(owner: string) {
  if (loadedOwners.has(owner)) return;
  loadedOwners.add(owner);
  try {
    const [raw, zoneRaw] = await Promise.all([AsyncStorage.getItem(stateKey(owner)), AsyncStorage.getItem(zoneEventsKey(owner))]);
    if (raw) cache.set(owner, { ...emptyState(), ...(JSON.parse(raw) as Partial<InsightsState>) });
    if (zoneRaw) {
      const parsed = JSON.parse(zoneRaw) as unknown;
      if (Array.isArray(parsed)) zoneCache.set(owner, parsed as ZoneEvent[]);
    }
  } catch (error) {
    console.warn('تعذر تحميل حالة المساعد:', error);
  }
  emit();
}

function updateState(owner: string, change: (state: InsightsState) => InsightsState) {
  const next = change(cache.get(owner) ?? emptyState());
  cache.set(owner, next);
  emit();
  AsyncStorage.setItem(stateKey(owner), JSON.stringify(next)).catch(() => undefined);
}

function recordMessage(state: InsightsState, kind: AgentMessage['kind'], title: string, body: string, at: Date): InsightsState {
  const message: AgentMessage = { id: `${at.getTime()}-${Math.random().toString(36).slice(2, 8)}`, date: at.toISOString(), kind, title, body };
  return { ...state, messages: [message, ...state.messages].slice(0, 30) };
}

// MARK: - الإشعارات

const notificationsUnavailable =
  Platform.OS === 'web' || (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

export const ASSISTANT_CHANNEL = 'assistant';
const DAILY_STATUS_ID = 'assistant.dailyStatus';

async function ensureAssistantChannel(): Promise<boolean> {
  if (notificationsUnavailable) return false;
  try {
    if (!(await Notifications.getPermissionsAsync()).granted) return false;
    if (Platform.OS === 'android') {
      await Notifications.setNotificationChannelAsync(ASSISTANT_CHANNEL, {
        name: 'مساعد الرعاية الذكي',
        importance: Notifications.AndroidImportance.DEFAULT,
      });
    }
    return true;
  } catch {
    return false;
  }
}

/** إشعار فوري من المساعد (NotificationService.post في iOS). */
export async function postAssistantNotification(id: string, title: string, body: string): Promise<void> {
  if (!(await ensureAssistantChannel())) return;
  // رسائل المساعد غير عاجلة: منسق الإشعارات يرسلها الآن أو يجمعها في الملخص حسب حالة المستخدم.
  await routeNotification({ id, title, body, kind: 'assistant' }, async () => {
    try {
      await Notifications.scheduleNotificationAsync({
        identifier: id,
        content: { title, body, sound: true, data: { assistant: true } },
        // null = فوري؛ على أندرويد يُستخدم قناة التطبيق الافتراضية.
        trigger: null,
      });
    } catch (error) {
      console.warn('تعذر إرسال إشعار المساعد:', error);
    }
  });
}

async function scheduleDailyStatus(body: string): Promise<void> {
  if (!(await ensureAssistantChannel())) return;
  try {
    await Notifications.cancelScheduledNotificationAsync(DAILY_STATUS_ID);
    await Notifications.scheduleNotificationAsync({
      identifier: DAILY_STATUS_ID,
      content: { title: 'ملخص الحالة من مساعد جرعة', body, sound: true },
      trigger: { type: Notifications.SchedulableTriggerInputTypes.DAILY, hour: 9, minute: 0, channelId: ASSISTANT_CHANNEL },
    });
  } catch (error) {
    console.warn('تعذر جدولة ملخص الحالة:', error);
  }
}

async function cancelDailyStatus(): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    await Notifications.cancelScheduledNotificationAsync(DAILY_STATUS_ID);
  } catch {
    /* لا شيء */
  }
}

// MARK: - الخطاف

export interface InsightsValue {
  report: InsightsReport;
  /** رسائل المساعد داخل التطبيق (الأحدث أولاً). */
  messages: AgentMessage[];
  unreadCount: number;
  appliedActionIDs: Set<string>;
  isLoaded: boolean;
  dismiss: (insight: BehaviorInsight) => void;
  /** يطبّق التعديل المقترح على البيانات ويعلّم النمط كمعالَج. */
  apply: (insight: BehaviorInsight) => void;
  markMessagesViewed: () => void;
}

export function useInsights(): InsightsValue {
  const { owner, snapshot, settings, shiftUpcomingDoses, refillMedication, updateCaregiver, setSafeZone } = useStore();
  useSyncExternalStore(subscribe, () => version, () => version);
  const state = (owner && cache.get(owner)) || null;
  const isLoaded = Boolean(owner && loadedOwners.has(owner));
  const zoneEvents = owner ? zoneCache.get(owner) : undefined;

  useEffect(() => {
    if (owner) loadState(owner);
  }, [owner]);

  const dismissed = state?.dismissed;
  const report = useMemo(
    () =>
      analyzeInsights({
        items: snapshot.items,
        medications: snapshot.medications,
        caregivers: snapshot.caregivers,
        safeZone: snapshot.safeZone,
        zoneEvents,
        profile: snapshot.profile,
        dismissed,
      }),
    [snapshot.items, snapshot.medications, snapshot.caregivers, snapshot.safeZone, snapshot.profile, zoneEvents, dismissed]
  );

  // الفحص الاستباقي: إشعار عن كل خلل جديد غير معلوماتي، وملخص الحالة اليومي في التاسعة.
  // يؤخَّر قليلاً حتى يتم بعد إعادة بناء تذكيرات الجرعات في المخزن (التي تحذف كل المجدول).
  const assistantEnabled = settings.assistantNotifications;
  useEffect(() => {
    if (!owner || !isLoaded) return;
    if (!assistantEnabled) {
      cancelDailyStatus();
      return;
    }
    const timer = setTimeout(async () => {
      const now = new Date();
      const current = cache.get(owner) ?? emptyState();
      const fresh = report.insights.filter((insight) => {
        if (insight.severity === 'info') return false;
        const last = current.notified[insight.id];
        return !last || now.getTime() - new Date(last).getTime() >= NOTIFY_COOLDOWN_MS;
      });
      if (fresh.length) {
        for (const insight of fresh) {
          await postAssistantNotification(`assistant.${insight.id}`, insight.title, `${insight.detail} ${insight.suggestion}`);
          logAgent('insights', 'رصد نمط', 'info', insight.title);
        }
        updateState(owner, (s) => {
          let next = s;
          for (const insight of fresh) {
            next = recordMessage({ ...next, notified: { ...next.notified, [insight.id]: now.toISOString() } }, 'insight', insight.title, insight.suggestion, now);
          }
          return next;
        });
      }
      const today = now.toDateString();
      const totalToday = snapshot.items.filter((i) => i.type === 'medication' && new Date(i.time).toDateString() === today).length;
      await scheduleDailyStatus(weeklySummaryText(report, totalToday));
    }, 2500);
    return () => clearTimeout(timer);
  }, [owner, isLoaded, assistantEnabled, report, snapshot.items]);

  const dismiss = useCallback(
    (insight: BehaviorInsight) => {
      if (!owner) return;
      logAgent('insights', 'تجاهل توصية', 'overridden', insight.title);
      updateState(owner, (s) => ({ ...s, dismissed: { ...s.dismissed, [insight.id]: new Date().toISOString() } }));
    },
    [owner]
  );

  const apply = useCallback(
    (insight: BehaviorInsight) => {
      if (!owner || !insight.action) return;
      const action = insight.action;
      switch (action.kind) {
        case 'shiftMedication':
          shiftUpcomingDoses(action.name, action.minutes);
          break;
        case 'refill':
          refillMedication(action.name);
          break;
        case 'enableCaregiverLateAlerts':
          for (const caregiver of snapshot.caregivers) {
            updateCaregiver({ ...caregiver, notifications: { ...caregiver.notifications, doseLate: true } });
          }
          break;
        case 'widenSafeZone':
          if (snapshot.safeZone) setSafeZone({ ...snapshot.safeZone, radius: snapshot.safeZone.radius + action.byMeters });
          break;
      }
      const changeTitle = insight.actionTitle ?? 'تم تطبيق تعديل';
      logAgent('insights', 'تطبيق توصية', 'accepted', insight.title);
      // يُبلَّغ المستخدم بكل تغيير يجريه المساعد على جدوله.
      postAssistantNotification(`assistant.change.${insight.id}`, 'تم تعديل الجدول', `${changeTitle} بناءً على: ${insight.title}`);
      const now = new Date();
      updateState(owner, (s) =>
        recordMessage(
          { ...s, applied: s.applied.includes(insight.id) ? s.applied : [...s.applied, insight.id], dismissed: { ...s.dismissed, [insight.id]: now.toISOString() } },
          'change',
          'تم تعديل الجدول',
          changeTitle,
          now
        )
      );
    },
    [owner, snapshot.caregivers, snapshot.safeZone, shiftUpcomingDoses, refillMedication, updateCaregiver, setSafeZone]
  );

  const markMessagesViewed = useCallback(() => {
    if (!owner) return;
    updateState(owner, (s) => ({ ...s, viewedAt: new Date().toISOString() }));
  }, [owner]);

  const stateMessages = state?.messages;
  const messages = useMemo(() => stateMessages ?? [], [stateMessages]);
  const viewedAt = state?.viewedAt ?? null;
  const unreadCount = useMemo(() => {
    if (!viewedAt) return messages.length;
    const since = new Date(viewedAt).getTime();
    return messages.filter((m) => new Date(m.date).getTime() > since).length;
  }, [messages, viewedAt]);
  const applied = state?.applied;
  const appliedActionIDs = useMemo(() => new Set(applied ?? []), [applied]);

  return { report, messages, unreadCount, appliedActionIDs, isLoaded, dismiss, apply, markMessagesViewed };
}
