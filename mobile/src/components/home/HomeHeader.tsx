import { router } from 'expo-router';
import { Image, Pressable, View } from 'react-native';

import { AlertsBell } from '@/components/alerts/AlertsBell';
import { Ionicons, ProgressRing, T } from '@/components/ui';
import { dayPeriod, toArabicDigits } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** تحية بحسب فترة اليوم. */
export function greeting(date = new Date()): string {
  switch (dayPeriod(date)) {
    case 'morning':
      return 'صباح الخير';
    case 'afternoon':
      return 'طاب يومك';
    case 'evening':
      return 'مساء الخير';
    default:
      return 'ليلة هادئة';
  }
}

/** «الأحد، ٢٣ ربيع الآخر ١٤٤٨ هـ | ١١ أكتوبر ٢٠٢٦ م» كما في HomeHeaderView. */
export function dateLine(date: Date): string {
  const weekday = date.toLocaleDateString('ar', { weekday: 'long' });
  const gregorian = date.toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' });
  try {
    const hijri = new Intl.DateTimeFormat('ar-SA-u-ca-islamic-umalqura-nu-arab', { day: 'numeric', month: 'long', year: 'numeric' }).format(date);
    return `${weekday}، ${hijri} | ${gregorian} م`;
  } catch {
    return `${weekday}، ${gregorian}`;
  }
}

/**
 * الترويسة العلوية (HomeHeaderView + شريط الأدوات): جرس التنبيهات، ترحيب مخصص بالفترة،
 * التاريخ الهجري والميلادي، حلقة الإنجاز اليومي، وصورة الملف التي تنتقل إلى تبويب «ملفي».
 */
export function HomeHeader({ name, date, takenCount, totalDoses }: { name: string; date: Date; takenCount: number; totalDoses: number }) {
  const colors = useColors();
  const { snapshot } = useStore();
  const profile = snapshot.profile;
  const photo = typeof profile?.photoData === 'string' && profile.photoData.length > 0 ? `data:image/jpeg;base64,${profile.photoData}` : null;

  return (
    <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 4, gap: 6 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
        <AlertsBell />
        <Pressable
          onPress={() => router.navigate('/(tabs)/profile')}
          accessibilityRole="button"
          accessibilityLabel="الملف الشخصي"
          style={({ pressed }) => ({ width: 44, height: 44, alignItems: 'center', justifyContent: 'center', opacity: pressed ? 0.6 : 1 })}
        >
          {photo ? (
            <Image source={{ uri: photo }} style={{ width: 34, height: 34, borderRadius: 17 }} />
          ) : (
            <View style={{ width: 34, height: 34, borderRadius: 17, backgroundColor: colors.tint + '22', alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="person" size={18} color={colors.tint} />
            </View>
          )}
        </Pressable>
      </View>

      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <View style={{ flex: 1, gap: 4 }}>
          <T weight="bold" size={22} numberOfLines={1}>
            {greeting()}، {name} 👋
          </T>
          <T size={12} color={colors.textSecondary} numberOfLines={1} adjustsFontSizeToFit minimumFontScale={0.75}>
            {dateLine(date)}
          </T>
        </View>
        <ProgressRing progress={totalDoses ? takenCount / totalDoses : 0} size={60} color={colors.success}>
          <T weight="bold" size={14} center accessibilityLabel={`تناولت ${takenCount} من ${totalDoses} جرعات اليوم`}>
            {toArabicDigits(takenCount)}/{toArabicDigits(totalDoses)}
          </T>
          <T size={10} color={colors.textSecondary} center style={{ marginTop: -4 }}>
            جرعات
          </T>
        </ProgressRing>
      </View>
    </View>
  );
}
