import AsyncStorage from '@react-native-async-storage/async-storage';
import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Notifications from 'expo-notifications';
import { useCallback, useEffect, useMemo, useState } from 'react';
import { Platform } from 'react-native';

import { newID, type DailyRoutine, type NotificationTone } from './model';

/** مطابق لـ HydrationReminders.swift: تذكيرات الماء ورسائل التوعية وسجل الشرب اليومي. */

export interface HydrationPlan {
  isEnabled: boolean;
  intervalHours: number;
  routine: DailyRoutine;
  tone: NotificationTone;
}

export const HYDRATION_IDENTIFIER_PREFIX = 'water.';
export const HYDRATION_MAX_REMINDERS = 7;
export const HYDRATION_INTERVAL_OPTIONS = [2, 3, 4];
export const HYDRATION_DAILY_GOAL_ML = 2000;

export const hydrationPresets: { title: string; ml: number }[] = [
  { title: 'كوب', ml: 200 },
  { title: 'قارورة صغيرة', ml: 330 },
  { title: 'قارورة متوسطة', ml: 500 },
  { title: 'قارورة', ml: 1000 },
  { title: 'قارورة كبيرة', ml: 1500 },
  { title: 'قارورة كبيرة جداً', ml: 2000 },
];

export const hydrationTips: string[] = [
  'كوب ماء الآن يساعد كليتيك على التخلص من بقايا الأدوية.',
  'الجفاف يزيد الدوخة وخطر السقوط لدى كبار السن. اشرب كوباً.',
  'اشرب الماء مع الدواء بكوب كامل، لا برشفة واحدة، ليصل الدواء بسلام.',
  'العطش يأتي متأخراً بعد الستين. لا تنتظره، اشرب الآن.',
  'لون البول الداكن علامة على نقص الماء. كوب الآن يعيده فاتحاً.',
  'الماء يساعد على التركيز والذاكرة. كوب صغير يكفي.',
  'في الطقس الحار يحتاج جسمك ماءً أكثر، خاصة مع مدرّات البول.',
  'رشفات متفرقة على مدار اليوم أفضل من كمية كبيرة دفعة واحدة.',
  'اشرب كوباً قبل الوجبة بنصف ساعة؛ يساعد الهضم وامتصاص الدواء.',
  'الشاي والقهوة لا يعوّضان الماء. اجعل كوب الماء هو الأساس.',
  'الإمساك من أول علامات قلة الماء. كوب الآن يساعد.',
  'احتفظ بزجاجة ماء قريبة منك دائماً لتتذكر الشرب.',
  'الصداع الخفيف قد يكون عطشاً. جرّب كوب ماء قبل المسكّن.',
  'الماء يخفف جفاف الفم الذي تسببه بعض الأدوية.',
  'هدفك اليوم ٨ أكواب تقريباً، إلا إن حدّد طبيبك كمية أخرى.',
];

/** أوقات التذكير اليومية بالدقائق: من بعد الاستيقاظ بساعة إلى قبل النوم بساعة. */
export function hydrationReminderMinutes(plan: HydrationPlan): number[] {
  const interval = Math.max(1, plan.intervalHours) * 60;
  const start = plan.routine.wakeMinutes + 60;
  const end = plan.routine.bedtimeMinutes - 60;
  if (end <= start) return [];
  const minutes: number[] = [];
  for (let m = start; m <= end && minutes.length < HYDRATION_MAX_REMINDERS; m += interval) minutes.push(m);
  return minutes;
}

export function hydrationTipOfTheDay(date = new Date()): string {
  const start = new Date(date.getFullYear(), 0, 0);
  const dayOfYear = Math.floor((date.getTime() - start.getTime()) / 86400000);
  return hydrationTips[dayOfYear % hydrationTips.length];
}

const notificationsUnavailable =
  Platform.OS === 'web' || (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

/** يعيد بناء تذكيرات الماء وفق الخطة؛ يحذفها كلها عند الإيقاف. */
export async function syncHydrationReminders(plan: HydrationPlan): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    const scheduled = await Notifications.getAllScheduledNotificationsAsync();
    await Promise.all(
      scheduled
        .filter((request) => request.identifier.startsWith(HYDRATION_IDENTIFIER_PREFIX))
        .map((request) => Notifications.cancelScheduledNotificationAsync(request.identifier))
    );
    if (!plan.isEnabled) return;
    const permission = await Notifications.getPermissionsAsync();
    if (!permission.granted) return;
    const minutes = hydrationReminderMinutes(plan);
    for (let index = 0; index < minutes.length; index++) {
      await Notifications.scheduleNotificationAsync({
        identifier: `${HYDRATION_IDENTIFIER_PREFIX}${index}`,
        content: { title: 'وقت شرب الماء 💧', body: hydrationTips[index % hydrationTips.length], sound: true },
        trigger: {
          type: Notifications.SchedulableTriggerInputTypes.DAILY,
          hour: Math.floor(minutes[index] / 60),
          minute: minutes[index] % 60,
          channelId: 'doses',
        },
      });
    }
  } catch (error) {
    console.warn('تعذرت جدولة تذكيرات الماء:', error);
  }
}

// MARK: - سجل الشرب اليومي (HydrationLogModel)

export interface HydrationEntry {
  id: string;
  amountML: number;
  loggedAt: string;
}

const entriesKey = (owner: string) => `jorah.hydration.entriesToday.${owner}`;
const dayKey = (owner: string) => `jorah.hydration.loggedDay.${owner}`;
const historyKey = (owner: string) => `jorah.hydration.history.${owner}`;
const MAX_HISTORY_DAYS = 120;

/** مجموع ما شُرب في يوم مضى، يُحفظ عند تبدّل اليوم لبناء إحصاءات الفترات السابقة (HydrationDay في iOS). */
export interface HydrationDay {
  /** تاريخ اليوم المحلي بصيغة YYYY-MM-DD. */
  day: string;
  totalML: number;
}

export const localDayKey = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;

/** آخر `count` أياماً من الأقدم إلى اليوم، ويكون الأخير اليوم الحالي بمجموعه الحي؛ الأيام بلا تسجيل بصفر. */
export function hydrationRecentDays(history: HydrationDay[], mlToday: number, count: number, now = new Date()): HydrationDay[] {
  const days: HydrationDay[] = [];
  for (let offset = count - 1; offset >= 0; offset--) {
    const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - offset);
    const key = localDayKey(date);
    days.push({ day: key, totalML: offset === 0 ? mlToday : history.find((entry) => entry.day === key)?.totalML ?? 0 });
  }
  return days;
}

export interface HydrationSummary {
  days: HydrationDay[];
  loggedDays: number;
  averageML: number;
  daysMetGoal: number;
  best: HydrationDay | null;
}

/** ملخص فترة: المتوسط على الأيام المسجَّلة فقط، وعدد أيام بلوغ الهدف، وأفضل يوم. */
export function hydrationSummary(history: HydrationDay[], mlToday: number, count: number, now = new Date()): HydrationSummary {
  const days = hydrationRecentDays(history, mlToday, count, now);
  const logged = days.filter((day) => day.totalML > 0);
  return {
    days,
    loggedDays: logged.length,
    averageML: logged.length ? Math.round(logged.reduce((sum, day) => sum + day.totalML, 0) / logged.length) : 0,
    daysMetGoal: days.filter((day) => day.totalML >= HYDRATION_DAILY_GOAL_ML).length,
    best: logged.reduce<HydrationDay | null>((best, day) => (!best || day.totalML > best.totalML ? day : best), null),
  };
}

/**
 * كمية مقترحة ليومك القادم بناءً على متوسط أيامك السبعة الماضية المسجَّلة (بدون اليوم): تزيد ٢٥٠ مل تدريجياً
 * فوق المتوسط بدل القفز للهدف الكامل، ولا تتجاوز الهدف. null إن لم يوجد سجل سابق كافٍ (يومان على الأقل).
 */
export function suggestedHydrationTarget(history: HydrationDay[], now = new Date()): number | null {
  const past = hydrationRecentDays(history, 0, 8, now).slice(0, -1).filter((day) => day.totalML > 0);
  if (past.length < 2) return null;
  const average = Math.floor(past.reduce((sum, day) => sum + day.totalML, 0) / past.length);
  if (average >= HYDRATION_DAILY_GOAL_ML - 100) return HYDRATION_DAILY_GOAL_ML;
  return Math.min(HYDRATION_DAILY_GOAL_ML, Math.max(1000, Math.floor((average + 250 + 25) / 50) * 50));
}

/** سجل شرب الماء لليوم الحالي للمالك المحدّد؛ يُصفَّر تلقائياً مع تبدّل اليوم. */
export function useHydrationLog(owner: string | null) {
  const [entries, setEntries] = useState<HydrationEntry[]>([]);
  const [history, setHistory] = useState<HydrationDay[]>([]);
  const today = new Date().toDateString();

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    (async () => {
      const [savedDay, savedEntries, savedHistory] = await Promise.all([
        AsyncStorage.getItem(dayKey(owner)),
        AsyncStorage.getItem(entriesKey(owner)),
        AsyncStorage.getItem(historyKey(owner)),
      ]);
      if (cancelled) return;
      let loadedHistory: HydrationDay[] = [];
      try {
        const parsed = savedHistory ? (JSON.parse(savedHistory) as unknown) : [];
        if (Array.isArray(parsed)) loadedHistory = parsed as HydrationDay[];
      } catch {
        loadedHistory = [];
      }
      if (savedDay === today && savedEntries) {
        try {
          setEntries(JSON.parse(savedEntries) as HydrationEntry[]);
          setHistory(loadedHistory);
          return;
        } catch {
          // ملف تالف: نبدأ يوماً جديداً.
        }
      }
      // تبدّل اليوم: يُحفظ مجموع اليوم المنقضي في السجل التاريخي قبل التصفير.
      const previous = savedDay ? new Date(savedDay) : null;
      if (previous && !Number.isNaN(previous.getTime()) && savedEntries) {
        try {
          const total = (JSON.parse(savedEntries) as HydrationEntry[]).reduce((sum, entry) => sum + entry.amountML, 0);
          if (total > 0) {
            const key = localDayKey(previous);
            loadedHistory = [...loadedHistory.filter((entry) => entry.day !== key), { day: key, totalML: total }]
              .sort((a, b) => a.day.localeCompare(b.day))
              .slice(-MAX_HISTORY_DAYS);
            AsyncStorage.setItem(historyKey(owner), JSON.stringify(loadedHistory));
          }
        } catch {
          // سجل اليوم السابق تالف: لا يُحفظ شيء منه.
        }
      }
      setHistory(loadedHistory);
      setEntries([]);
      AsyncStorage.multiSet([[dayKey(owner), today], [entriesKey(owner), '[]']]);
    })();
    return () => {
      cancelled = true;
    };
  }, [owner, today]);

  const persist = useCallback(
    (next: HydrationEntry[]) => {
      setEntries(next);
      if (owner) AsyncStorage.multiSet([[dayKey(owner), today], [entriesKey(owner), JSON.stringify(next)]]);
    },
    [owner, today]
  );

  const logAmount = useCallback(
    (ml: number) => {
      if (ml <= 0) return;
      persist([...entries, { id: newID(), amountML: Math.round(ml), loggedAt: new Date().toISOString() }]);
    },
    [entries, persist]
  );
  const undoLast = useCallback(() => persist(entries.slice(0, -1)), [entries, persist]);
  const removeEntry = useCallback((id: string) => persist(entries.filter((entry) => entry.id !== id)), [entries, persist]);

  const mlToday = useMemo(() => entries.reduce((sum, entry) => sum + entry.amountML, 0), [entries]);
  const lastLoggedAmount = entries.length ? entries[entries.length - 1].amountML : null;

  return { entries, history, mlToday, lastLoggedAmount, logAmount, undoLast, removeEntry, goalML: HYDRATION_DAILY_GOAL_ML };
}
