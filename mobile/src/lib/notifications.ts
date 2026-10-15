import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Notifications from 'expo-notifications';
import { Platform } from 'react-native';

import type { ReminderItem } from './model';

/** قناة أندرويد للجرعات: أهمية عالية حتى تظهر كإشعار منبثق مع الصوت. */
export const DOSE_CHANNEL = 'doses';
export const DOSE_CATEGORY = 'dose';
export const TAKEN_ACTION = 'taken';
export const SNOOZE_ACTION = 'snooze';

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
const notificationsUnavailable =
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
    prepared = true;
  }
  const current = await Notifications.getPermissionsAsync();
  if (current.granted) return true;
  const requested = await Notifications.requestPermissionsAsync();
  return requested.granted;
}

/** يحذف تذكيرات الجرعات السابقة ويجدول الجرعات المعلّقة القادمة. */
export async function syncDoseNotifications(items: ReminderItem[]): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    if (!(await Notifications.getPermissionsAsync()).granted) return;
  } catch {
    return;
  }
  await Notifications.cancelAllScheduledNotificationsAsync();

  const now = Date.now();
  const upcoming = items
    .filter((item) => item.type === 'medication' && item.status === 'pending')
    .map((item) => ({ item, at: new Date(item.time).getTime() }))
    .filter(({ at }) => at > now && at < now + HORIZON_MS)
    .sort((a, b) => a.at - b.at)
    .slice(0, MAX_SCHEDULED);

  for (const { item, at } of upcoming) {
    await Notifications.scheduleNotificationAsync({
      content: {
        title: `حان وقت ${item.title} 💊`,
        body: item.detail || 'لا تنسَ جرعتك الآن.',
        categoryIdentifier: DOSE_CATEGORY,
        data: { itemId: item.id },
        sound: true,
        priority: Notifications.AndroidNotificationPriority.MAX,
      },
      trigger: {
        type: Notifications.SchedulableTriggerInputTypes.DATE,
        date: new Date(at),
        channelId: DOSE_CHANNEL,
      },
    });
  }
}
