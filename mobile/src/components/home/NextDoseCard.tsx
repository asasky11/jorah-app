import { useEffect, useState } from 'react';
import { Animated, Easing, View } from 'react-native';

import { Card, Ionicons, PillIcon, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { formatTime, isDoseActionable, toArabicDigits, type ReminderItem } from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** كبسولة الوقت بجانب أيقونة الساعة (TimePill). */
export function TimePill({ time }: { time: Date }) {
  const colors = useColors();
  return (
    <View style={{ paddingHorizontal: 10, height: 30, borderRadius: 15, backgroundColor: colors.field, flexDirection: 'row', alignItems: 'center', gap: 4 }}>
      <Ionicons name="time-outline" size={14} color={colors.textPrimary} />
      <T weight="semibold" size={13}>
        {formatTime(time)}
      </T>
    </View>
  );
}

/** الوقت المتبقي بصيغة عربية قصيرة: «خلال ٢٥ دقيقة» أو «خلال ٣ ساعات». */
export function remainingLabel(ms: number): string {
  const minutes = Math.max(1, Math.round(ms / 60000));
  if (minutes < 60) return `خلال ${toArabicDigits(minutes)} دقيقة`;
  const hours = Math.round(minutes / 60);
  return `خلال ${toArabicDigits(hours)} ${hours <= 10 && hours >= 3 ? 'ساعات' : hours === 1 ? 'ساعة' : hours === 2 ? 'ساعتين' : 'ساعة'}`;
}

/** تنويه الجرعة القادمة مكان الأزرار (UpcomingDoseNotice): للعلم فقط، والأزرار تظهر عند حلول موعدها. */
export function UpcomingDoseNotice({ time }: { time: Date }) {
  const colors = useColors();
  return (
    <View
      accessible
      style={{ minHeight: metrics.buttonHeight, paddingHorizontal: 12, paddingVertical: 8, borderRadius: metrics.innerRadius, backgroundColor: colors.primary + '14', flexDirection: 'row', alignItems: 'center', gap: 10 }}
    >
      <Ionicons name="time-outline" size={18} color={colors.primary} />
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={14}>
          القادمة • {formatTime(time)}
        </T>
        <T size={12} color={colors.textSecondary}>
          يمكنك تأكيدها عند حلول موعدها.
        </T>
      </View>
    </View>
  );
}

/**
 * بطاقة الجرعة التالية (NextDoseCard): أبرز عنصر في الشاشة، بإطار متحرك عند حلول وقتها،
 * أيقونة حمراء للأدوية الحرجة، سؤال التوجيه عند الاستحقاق أو الوقت المتبقي، وزرا «تم التناول» و«تأجيل ١٥ د»
 * عند حلول الموعد فقط؛ قبله تُعرض الجرعة «القادمة» للعلم بلا أزرار.
 */
export function NextDoseCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snooze, skip, snapshot } = useStore();
  const now = useNow();
  const time = new Date(item.time);
  const isDue = isDoseActionable(item, now);
  const isOverdue = isDue && time.getTime() + 15 * 60000 < now;
  const medication = snapshot.medications.find((m) => m.name === item.title);

  return (
    <View>
      <Card style={{ borderWidth: 2, borderColor: isDue ? 'transparent' : colors.cardBorder, gap: 14 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: item.isCritical ? colors.alert : colors.primary, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="medical" size={18} color="#fff" />
          </View>
          <T weight="semibold" size={14} color={isDue ? colors.alert : colors.textSecondary} style={{ flex: 1 }}>
            {isOverdue ? 'جرعة متأخرة' : isDue ? 'حان وقت الجرعة' : 'الجرعة القادمة'}
          </T>
          <TimePill time={time} />
        </View>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          {medication && <PillIcon shape={medication.shape} color={medication.color} size={52} />}
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={21}>
              {item.title}
            </T>
            {!!item.detail && (
              <T size={14} color={colors.textSecondary}>
                {item.detail}
              </T>
            )}
          </View>
        </View>

        <T size={13} weight={isDue ? 'semibold' : 'regular'} color={isDue ? colors.textPrimary : colors.textSecondary}>
          {isDue ? 'حان وقت الجرعة الآن، ماذا تريد أن تفعل؟' : remainingLabel(time.getTime() - now)}
        </T>

        {!isDue ? (
          <UpcomingDoseNotice time={time} />
        ) : (
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <PrimaryButton title="تم التناول" icon="checkmark" onPress={() => markTaken(item.id)} height={metrics.buttonHeight} style={{ flex: 1 }} />
            <SecondaryButton
              title="تأجيل ١٥ د"
              icon="alarm-outline"
              onPress={() => snooze(item.id)}
              color={colors.warning}
              style={{ flex: 1, backgroundColor: colors.warning + '24', borderWidth: 0 }}
            />
            {isOverdue && (
              <SecondaryButton
                title="تخطي"
                icon="close"
                onPress={() => skip(item.id)}
                color={colors.alert}
                style={{ paddingHorizontal: 10, backgroundColor: colors.alert + '14', borderWidth: 0 }}
              />
            )}
          </View>
        )}
      </Card>
      {isDue && <PulsingBorder />}
    </View>
  );
}

/** إطار ينبض ببطء حول البطاقة المستحقة لجذب الانتباه (بديل AnimatedGradientBorder). */
function PulsingBorder() {
  const colors = useColors();
  const [pulse] = useState(() => new Animated.Value(0));
  useEffect(() => {
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(pulse, { toValue: 1, duration: 1600, easing: Easing.inOut(Easing.ease), useNativeDriver: false }),
        Animated.timing(pulse, { toValue: 0, duration: 1600, easing: Easing.inOut(Easing.ease), useNativeDriver: false }),
      ])
    );
    loop.start();
    return () => loop.stop();
  }, [pulse]);
  const borderColor = pulse.interpolate({ inputRange: [0, 1], outputRange: [colors.success, colors.warning] });
  return (
    <Animated.View pointerEvents="none" style={{ position: 'absolute', top: 0, bottom: 0, start: 0, end: 0, borderRadius: metrics.cardRadius, borderWidth: 2, borderColor }} />
  );
}
