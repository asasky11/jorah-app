import { useEffect, useState } from 'react';
import { Animated, Easing, Pressable, View } from 'react-native';

import { DoseActionSheet } from '@/components/home/DoseActionSheet';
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
export function UpcomingDoseNotice({ time, title }: { time: Date; title?: string }) {
  const colors = useColors();
  return (
    <View
      accessible
      style={{ minHeight: metrics.buttonHeight, paddingHorizontal: 12, paddingVertical: 8, borderRadius: metrics.innerRadius, backgroundColor: colors.primary + '14', flexDirection: 'row', alignItems: 'center', gap: 10 }}
    >
      <Ionicons name="time-outline" size={18} color={colors.primary} />
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={14} numberOfLines={1}>
          القادمة{title ? `: ${title}` : ''} • {formatTime(time)}
        </T>
        <T size={12} color={colors.textSecondary}>
          يمكنك تأكيدها عند حلول موعدها.
        </T>
      </View>
    </View>
  );
}

/** بطاقة مختصرة حين لا جرعة مستحقة الآن: طمأنة وموعد الجرعة القادمة (تبقى مطوية حتى حينه). */
export function NoDoseNowCard({ next }: { next: ReminderItem | null }) {
  const colors = useColors();
  return (
    <Card style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
        <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: colors.success, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="checkmark-done" size={18} color="#fff" />
        </View>
        <T weight="semibold" size={14} style={{ flex: 1 }}>
          {next ? 'لا جرعات مستحقة الآن' : 'أنجزت جرعات اليوم كلها'}
        </T>
      </View>
      {next ? <UpcomingDoseNotice time={new Date(next.time)} title={next.title} /> : null}
    </Card>
  );
}

/**
 * بطاقة الجرعة التالية (NextDoseCard): أبرز عنصر في الشاشة، بإطار متحرك عند حلول وقتها،
 * أيقونة حمراء للأدوية الحرجة، سؤال التوجيه عند الاستحقاق أو الوقت المتبقي، وزرا «أخذت الدواء» و«تأجيل»
 * و«خيارات أخرى» (تخطّي، نفد المخزون، أوقفه الطبيب) عند حلول الموعد فقط؛ قبله تُعرض الجرعة «القادمة» للعلم بلا أزرار.
 */
export function NextDoseCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const { markTaken, snapshot } = useStore();
  const now = useNow();
  const time = new Date(item.time);
  const isDue = isDoseActionable(item, now);
  const isOverdue = isDue && time.getTime() + 15 * 60000 < now;
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const [sheet, setSheet] = useState<'main' | 'snooze' | null>(null);
  const lateMinutes = Math.max(0, Math.round((now - time.getTime()) / 60000));
  const lateText =
    lateMinutes < 60
      ? `${toArabicDigits(lateMinutes)} دقيقة`
      : `${toArabicDigits(Math.floor(lateMinutes / 60))} ${Math.floor(lateMinutes / 60) === 1 ? 'ساعة' : Math.floor(lateMinutes / 60) === 2 ? 'ساعتين' : 'ساعات'}`;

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

        <T size={13} weight={isDue ? 'semibold' : 'regular'} color={isOverdue ? colors.alert : isDue ? colors.textPrimary : colors.textSecondary}>
          {isOverdue ? `تأخرت ${lateText} عن موعدها. خذها الآن إن لم تكن قد أخذتها.` : isDue ? 'حان وقت الجرعة الآن، ماذا تريد أن تفعل؟' : remainingLabel(time.getTime() - now)}
        </T>
        {item.snoozeCount > 0 && (
          <T size={11} color={colors.warning}>
            {item.snoozeCount === 1 ? 'أُجِّلت مرة' : `أُجِّلت ${toArabicDigits(item.snoozeCount)} مرات`}
          </T>
        )}

        {!isDue ? (
          <UpcomingDoseNotice time={time} />
        ) : (
          <View style={{ gap: 10 }}>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <PrimaryButton title="أخذت الدواء" icon="checkmark" onPress={() => markTaken(item.id)} height={metrics.buttonHeight} style={{ flex: 1.4 }} />
              <SecondaryButton
                title="تأجيل"
                icon="alarm-outline"
                onPress={() => setSheet('snooze')}
                color={colors.warning}
                style={{ flex: 1, backgroundColor: colors.warning + '24', borderWidth: 0 }}
              />
            </View>
            <Pressable
              onPress={() => setSheet('main')}
              accessibilityRole="button"
              accessibilityLabel="خيارات أخرى: تخطّي هذه الجرعة، نفد المخزون، أوقفت الدواء بأمر الطبيب"
              style={({ pressed }) => ({ minHeight: metrics.minTouch, borderRadius: metrics.innerRadius, backgroundColor: colors.field, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, opacity: pressed ? 0.8 : 1 })}
            >
              <Ionicons name="ellipsis-horizontal-circle" size={18} color={colors.textPrimary} />
              <T weight="semibold" size={14}>
                خيارات أخرى: تخطّي • نفد المخزون • أوقفه الطبيب
              </T>
            </Pressable>
          </View>
        )}
      </Card>
      {isDue && <PulsingBorder />}
      <DoseActionSheet item={sheet ? item : null} visible={!!sheet} initialStep={sheet ?? 'main'} onClose={() => setSheet(null)} />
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
