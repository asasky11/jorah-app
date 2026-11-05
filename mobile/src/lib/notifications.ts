import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Notifications from 'expo-notifications';
import { Platform } from 'react-native';

import { commonEffectsOf, sideEffectProfileFor } from './drugSideEffects';
import { CHECK_IN_DELAY_MS, allFeelings, feelingShortTitles, type CheckInFeeling } from './doseCheckIn';
import type { ReminderItem } from './model';
import type { NotificationPlan } from './notificationAgent';

/** قناة أندرويد للجرعات: أهمية عالية حتى تظهر كإشعار منبثق مع الصوت. */
export const DOSE_CHANNEL = 'doses';
export const DOSE_CATEGORY = 'dose';
export const TAKEN_ACTION = 'taken';
export const SNOOZE_ACTION = 'snooze';
/** إشعار «كيف تشعر؟» بعد ساعتين من تأكيد الجرعة (ReminderScheduler.checkInCategory في iOS). */
export const CHECK_IN_CATEGORY = 'checkin';
const CHECK_IN_ACTION_PREFIX = 'checkin.';
const CHECK_IN_ID_PREFIX = 'checkin.';
export const checkInActionID = (feeling: CheckInFeeling) => `${CHECK_IN_ACTION_PREFIX}${feeling}`;
/** يعيد الشعور إن كان معرّف الزر من أزرار المتابعة. */
export function feelingFromAction(actionIdentifier: string): CheckInFeeling | null {
  if (!actionIdentifier.startsWith(CHECK_IN_ACTION_PREFIX)) return null;
  const feeling = actionIdentifier.slice(CHECK_IN_ACTION_PREFIX.length) as CheckInFeeling;
  return allFeelings.includes(feeling) ? feeling : null;
}

/** أندرويد يسمح بعدد محدود من المنبهات؛ نجدول الأقرب فقط ونعيد البناء مع كل تغيير. */
const MAX_SCHEDULED = 40;
const HORIZON_MS = 3 * 24 * 60 * 60 * 1000;

Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldShowBanner: true,
    shouldShowList: true,
    shouldPlaySound: true,
    shouldSetBadge: false,
  }),
});

let prepared = false;

/**
 * Expo Go على أندرويد لا يدعم الإشعارات منذ SDK 53 (القنوات والجدولة ترمي أخطاء أصلية).
 * نعطّلها هناك بهدوء؛ تعمل كاملة في إصدار التطوير (expo run:android) وفي بناء EAS.
 */
export const notificationsUnavailable =
  Platform.OS === 'web' ||
  (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

/** القناة وأزرار الإشعار (تم التناول / تأجيل ١٥ دقيقة)، ثم طلب الإذن. */
export async function prepareNotifications(): Promise<boolean> {
  if (notificationsUnavailable) return false;
  try {
    return await prepareNotificationsUnsafe();
  } catch (error) {
    console.warn('تعذر تهيئة الإشعارات:', error);
    return false;
  }
}

async function prepareNotificationsUnsafe(): Promise<boolean> {
  if (!prepared) {
    if (Platform.OS === 'android') {
      // على أندرويد ١٣ لا يظهر طلب الإذن قبل وجود قناة.
      await Notifications.setNotificationChannelAsync(DOSE_CHANNEL, {
        name: 'تذكير الجرعات',
        importance: Notifications.AndroidImportance.MAX,
        vibrationPattern: [0, 300, 200, 300],
        lightColor: '#2D8A6B',
      });
    }
    await Notifications.setNotificationCategoryAsync(DOSE_CATEGORY, [
      { identifier: TAKEN_ACTION, buttonTitle: 'أخذت الدواء', options: { opensAppToForeground: false } },
      { identifier: SNOOZE_ACTION, buttonTitle: 'تأجيل ١٥ دقيقة', options: { opensAppToForeground: false } },
    ]);
    // أندرويد يعرض حتى ثلاثة أزرار؛ «مرتاح» و«دوخة» و«معدة» في الإشعار، و«تعب» من بطاقة الدواء داخل التطبيق.
    await Notifications.setNotificationCategoryAsync(
      CHECK_IN_CATEGORY,
      (['comfortable', 'dizzy', 'stomach'] as CheckInFeeling[]).map((feeling) => ({
        identifier: checkInActionID(feeling),
        buttonTitle: feelingShortTitles[feeling],
        options: { opensAppToForeground: false },
      }))
    );
    prepared = true;
  }
  const current = await Notifications.getPermissionsAsync();
  if (current.granted) return true;
  const requested = await Notifications.requestPermissionsAsync();
  return requested.granted;
}

/** يحذف تذكيرات الجرعات السابقة ويجدول الجرعات المعلّقة القادمة. */
export async function syncDoseNotifications(items: ReminderItem[], plan: NotificationPlan | null = null): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    if (!(await Notifications.getPermissionsAsync()).granted) return;
  } catch {
    return;
  }
  // تُلغى تذكيرات الجرعات فقط؛ إشعارات المتابعة بعد الجرعة وملخص المساعد اليومي تبقى.
  const scheduled = await Notifications.getAllScheduledNotificationsAsync().catch(() => []);
  for (const request of scheduled) {
    if (request.content.categoryIdentifier === DOSE_CATEGORY) {
      await Notifications.cancelScheduledNotificationAsync(request.identifier).catch(() => undefined);
    }
  }

  const now = Date.now();
  const pending = items.filter((item) => item.type === 'medication' && item.status === 'pending');
  // خطة منسق الإشعارات: تنبيه تمهيدي قبل الجرعة ومتابعات بعدها حسب حالة المستخدم.
  const requests: { at: number; content: Notifications.NotificationContentInput; kind: 'dose' | 'preAlert' | 'followUp' }[] = [];
  for (const item of pending) {
    const at = new Date(item.time).getTime();
    if (at <= now || at >= now + HORIZON_MS) continue;
    const timeSensitive = plan ? plan.timeSensitiveScope === 'all' || (plan.timeSensitiveScope === 'critical' && item.isCritical) : item.isCritical;
    requests.push({
      at,
      kind: 'dose',
      content: {
        title: `حان وقت ${item.title} 💊`,
        body: (item.detail || 'لا تنسَ جرعتك الآن.') + (item.isCritical ? ' • دواء حرج، لا تؤخره' : ''),
        categoryIdentifier: DOSE_CATEGORY,
        data: { itemId: item.id, kind: 'dose', scheduledAt: at },
        sound: true,
        priority: timeSensitive ? Notifications.AndroidNotificationPriority.MAX : Notifications.AndroidNotificationPriority.HIGH,
      },
    });
    const preAlertWanted = plan ? plan.preAlertScope === 'all' || (plan.preAlertScope === 'critical' && item.isCritical) : false;
    if (plan && preAlertWanted && plan.preAlertMinutes > 0 && at - plan.preAlertMinutes * 60000 > now) {
      requests.push({
        at: at - plan.preAlertMinutes * 60000,
        kind: 'preAlert',
        content: {
          title: `جرعتك بعد ${plan.preAlertMinutes} دقيقة`,
          body: `${item.title}${item.detail ? ` • ${item.detail}` : ''}. جهّز كوب ماء.`,
          data: { itemId: item.id, kind: 'preAlert' },
          sound: false,
          priority: Notifications.AndroidNotificationPriority.LOW,
        },
      });
    }
    for (const [index, minutes] of (plan?.followUpMinutes ?? []).entries()) {
      requests.push({
        at: at + minutes * 60000,
        kind: 'followUp',
        content: {
          title: 'لم تأخذ دواءك بعد',
          body: `${item.title} لا يزال في انتظارك. اضغط «أخذت الدواء» عند تناوله.`,
          categoryIdentifier: DOSE_CATEGORY,
          data: { itemId: item.id, kind: 'followUp', index, scheduledAt: at },
          sound: true,
          priority: Notifications.AndroidNotificationPriority.MAX,
        },
      });
    }
  }
  requests.sort((a, b) => a.at - b.at);
  for (const { at, content } of requests.slice(0, MAX_SCHEDULED)) {
    await Notifications.scheduleNotificationAsync({
      content: { ...content, categoryIdentifier: content.categoryIdentifier ?? DOSE_CATEGORY },
      trigger: { type: Notifications.SchedulableTriggerInputTypes.DATE, date: new Date(at), channelId: DOSE_CHANNEL },
    });
  }
}

/** نص سؤال المتابعة: يذكر أشيع آثار الدواء كما في نشرته الرسمية (FDA) إن كانت محفوظة، ليعرف المريض ما يراقبه. */
function checkInBody(item: ReminderItem): string {
  const base = 'لمسة واحدة تكفي؛ تساعدنا على تقييم استجابتك للعلاج.';
  const profile = sideEffectProfileFor(item.title);
  const titles = profile ? commonEffectsOf(profile).slice(0, 3).map((effect) => effect.titleAr) : [];
  return titles.length ? `${base} من آثاره الشائعة في نشرته الرسمية: ${titles.join('، ')}.` : base;
}

/** يجدول سؤال «كيف تشعر بعد الجرعة؟» بعد ساعتين من تأكيد التناول، بزر لكل شعور. */
export async function scheduleCheckInNotification(item: ReminderItem): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    if (!(await Notifications.getPermissionsAsync()).granted) return;
    await Notifications.scheduleNotificationAsync({
      identifier: `${CHECK_IN_ID_PREFIX}${item.id}`,
      content: {
        title: `كيف تشعر بعد ${item.title}؟`,
        body: checkInBody(item),
        categoryIdentifier: CHECK_IN_CATEGORY,
        data: { itemId: item.id, checkIn: true },
        sound: false,
      },
      trigger: {
        type: Notifications.SchedulableTriggerInputTypes.DATE,
        date: new Date(Date.now() + CHECK_IN_DELAY_MS),
        channelId: DOSE_CHANNEL,
      },
    });
  } catch (error) {
    console.warn('تعذر جدولة متابعة ما بعد الجرعة:', error);
  }
}

/** إشعار فوري من التطبيق (نصيحة بعد الجرعة أو رسالة المقيّم الدوائي). */
export async function postImmediateNotification(id: string, title: string, body: string): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    if (!(await Notifications.getPermissionsAsync()).granted) return;
    await Notifications.scheduleNotificationAsync({
      identifier: id,
      content: { title, body, sound: true, data: { assistant: true } },
      trigger: null,
    });
  } catch (error) {
    console.warn('تعذر إرسال الإشعار:', error);
  }
}
