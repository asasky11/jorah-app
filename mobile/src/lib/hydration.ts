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

/** سجل شرب الماء لليوم الحالي للمالك المحدّد؛ يُصفَّر تلقائياً مع تبدّل اليوم. */
export function useHydrationLog(owner: string | null) {
  const [entries, setEntries] = useState<HydrationEntry[]>([]);
  const today = new Date().toDateString();

  useEffect(() => {
    if (!owner) return;
    let cancelled = false;
    (async () => {
      const [savedDay, savedEntries] = await Promise.all([AsyncStorage.getItem(dayKey(owner)), AsyncStorage.getItem(entriesKey(owner))]);
      if (cancelled) return;
      if (savedDay === today && savedEntries) {
        try {
          setEntries(JSON.parse(savedEntries) as HydrationEntry[]);
          return;
        } catch {
          // ملف تالف: نبدأ يوماً جديداً.
        }
      }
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

  return { entries, mlToday, lastLoggedAmount, logAmount, undoLast, removeEntry, goalML: HYDRATION_DAILY_GOAL_ML };
}
