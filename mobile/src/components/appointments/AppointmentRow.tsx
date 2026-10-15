import * as Linking from 'expo-linking';
import { Pressable, View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import { formatTime, isSameDay, type ReminderItem } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/** يفتح موقعاً نصياً في تطبيق الخرائط (geo: على أندرويد، وخرائط قوقل على الويب كبديل). */
export async function openLocationInMaps(location: string) {
  const query = encodeURIComponent(location);
  const geo = `geo:0,0?q=${query}`;
  const web = `https://www.google.com/maps/search/?api=1&query=${query}`;
  try {
    if (await Linking.canOpenURL(geo)) {
      await Linking.openURL(geo);
      return;
    }
  } catch {
    // نسقط إلى رابط الويب.
  }
  await Linking.openURL(web);
}

/** يبدأ التوجيه بالسيارة إلى عنوان العيادة. */
export async function openDirections(location: string) {
  const query = encodeURIComponent(location);
  const native = `google.navigation:q=${query}`;
  const web = `https://www.google.com/maps/dir/?api=1&destination=${query}&travelmode=driving`;
  try {
    if (await Linking.canOpenURL(native)) {
      await Linking.openURL(native);
      return;
    }
  } catch {
    // نسقط إلى رابط الويب.
  }
  await Linking.openURL(web);
}

/** بطاقة موعد مختصرة (AppointmentCard في iOS): شريط أزرق، العنوان والطبيب، الوقت، وزر الخريطة. */
export function AppointmentRow({ item, onPress }: { item: ReminderItem; onPress: () => void }) {
  const colors = useColors();
  const time = new Date(item.time);
  const isToday = isSameDay(time, new Date());
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityHint="يفتح تفاصيل الموعد"
      style={({ pressed }) => ({
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        padding: 12,
        borderRadius: metrics.innerRadius,
        backgroundColor: colors.appointment + (pressed ? '26' : '14'),
        borderStartWidth: 3,
        borderStartColor: colors.appointment,
      })}
    >
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" numberOfLines={1}>
          {item.title}
        </T>
        {!!item.detail && (
          <T size={12} color={colors.textSecondary} numberOfLines={1}>
            {item.detail}
          </T>
        )}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
          <Ionicons name="time-outline" size={13} color={colors.appointment} />
          <T size={12} weight="semibold" color={colors.appointment} numberOfLines={1}>
            {formatTime(time)}
            {isToday ? '' : ` • ${time.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })}`}
          </T>
        </View>
      </View>
      {!!item.location && (
        <Pressable
          onPress={() => openLocationInMaps(item.location!)}
          accessibilityLabel="فتح موقع العيادة"
          hitSlop={6}
          style={{ width: 40, height: 40, borderRadius: 20, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.appointment + '22' }}
        >
          <Ionicons name="map" size={18} color={colors.appointment} />
        </Pressable>
      )}
      <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
    </Pressable>
  );
}
