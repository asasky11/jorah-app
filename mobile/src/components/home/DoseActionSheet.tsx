import * as Haptics from 'expo-haptics';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Modal, Platform, Pressable, ScrollView, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Chip, Ionicons, PillIcon, PrimaryButton, T, type IconName } from '@/components/ui';
import {
  formatTime,
  isDoseOverdue,
  patientSkipReasons,
  skipReasonTitles,
  snoozeOptions,
  toArabicDigits,
  type ReminderItem,
  type SkipReason,
} from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { fonts, metrics, useColors } from '@/theme';

type Step = 'main' | 'snooze' | 'skip' | 'stop';

/**
 * ورقة إجراءات الجرعة (DoseActionsSheet في iOS): كل ما يمكن للمريض فعله بجرعة حان وقتها، بأزرار كبيرة
 * وبخطوة واحدة: «أخذت الدواء»، «تأجيل» (بمدد مختلفة)، «تخطّي هذه الجرعة» (مع سبب اختياري)،
 * «نفد المخزون»، و«أوقفت الدواء بأمر الطبيب» (يُنهي جرعاته القادمة ويحفظ السبب والتاريخ ويبقي السجل).
 * كل إجراء يُحدِّث اللقطة المشتركة فيظهر على الجهاز الآخر.
 */
export function DoseActionSheet({ item, visible, initialStep = 'main', onClose }: { item: ReminderItem | null; visible: boolean; initialStep?: Step; onClose: () => void }) {
  return (
    <Modal visible={visible && !!item} transparent animationType="slide" onRequestClose={onClose}>
      <Pressable style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.4)' }} onPress={onClose} accessibilityLabel="إغلاق" />
      {/* يُعاد تركيب المحتوى مع كل فتح ليبدأ من الخطوة المطلوبة. */}
      {item ? <SheetBody key={`${visible}-${item.id}-${initialStep}`} item={item} initialStep={initialStep} onClose={onClose} /> : null}
    </Modal>
  );
}

function SheetBody({ item, initialStep, onClose }: { item: ReminderItem; initialStep: Step; onClose: () => void }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { snapshot, markTaken, snooze, skip, reportOutOfStock, stopMedication } = useStore();
  const [step, setStep] = useState<Step>(initialStep);
  const [skipReason, setSkipReason] = useState<SkipReason | null>(null);
  const [stopNote, setStopNote] = useState('');
  const now = useNow();
  const medication = snapshot.medications.find((m) => m.name === item.title);
  const time = new Date(item.time);
  const overdue = isDoseOverdue(item, now);

  const finish = (feedback: Haptics.NotificationFeedbackType, run: () => void) => {
    if (Platform.OS !== 'web') Haptics.notificationAsync(feedback).catch(() => {});
    run();
    onClose();
  };

  const confirmOutOfStock = () => {
    const title = 'نفد المخزون؟';
    const message = `ستُسجَّل هذه الجرعة متخطاة بسبب نفاد ${item.title}، ويُصفَّر مخزونه لنذكّرك بإعادة الصرف. الجرعات القادمة تبقى في الجدول.`;
    const run = () => finish(Haptics.NotificationFeedbackType.Warning, () => reportOutOfStock(item.id));
    if (Platform.OS === 'web') {
      if (window.confirm(`${title}\n${message}`)) run();
      return;
    }
    Alert.alert(title, message, [
      { text: 'نعم، نفد', onPress: run },
      { text: 'تراجع', style: 'cancel' },
    ]);
  };

  const confirmStop = () => finish(Haptics.NotificationFeedbackType.Warning, () => stopMedication(item.title, { doseId: item.id, note: stopNote }));

  return (
    <View
      style={{
        backgroundColor: colors.background,
        borderTopStartRadius: 24,
        borderTopEndRadius: 24,
        paddingTop: 12,
        paddingBottom: insets.bottom + 16,
        maxHeight: '88%',
        direction: 'rtl',
      }}
    >
      <View style={{ alignSelf: 'center', width: 40, height: 4, borderRadius: 2, backgroundColor: colors.separator, marginBottom: 8 }} />
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ paddingHorizontal: metrics.screenMargin, gap: 14 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          {step !== 'main' ? (
            <Pressable onPress={() => setStep('main')} accessibilityLabel="رجوع" accessibilityRole="button" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="arrow-forward" size={22} color={colors.textPrimary} />
            </Pressable>
          ) : medication ? (
            <PillIcon shape={medication.shape} color={medication.color} size={44} />
          ) : null}
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={18} numberOfLines={1}>
              {item.title}
            </T>
            <T size={13} color={colors.textSecondary} numberOfLines={1}>
              {item.detail ? `${item.detail} • ` : ''}
              {formatTime(time)}
              {overdue ? ' • متأخرة' : ''}
            </T>
          </View>
          <Pressable onPress={onClose} accessibilityLabel="إغلاق" accessibilityRole="button" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="close" size={22} color={colors.textSecondary} />
          </Pressable>
        </View>

        {step === 'main' && (
          <>
            <T size={14} weight="semibold">
              ماذا تريد أن تفعل بهذه الجرعة؟
            </T>
            <PrimaryButton title="أخذت الدواء" icon="checkmark-circle" height={56} onPress={() => finish(Haptics.NotificationFeedbackType.Success, () => markTaken(item.id))} />
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <ActionTile title="تأجيل" detail="ذكّرني لاحقاً" icon="alarm-outline" tint={colors.warning} onPress={() => setStep('snooze')} />
              <ActionTile title="تخطّي" detail="هذه الجرعة فقط" icon="play-skip-forward-outline" tint={colors.textSecondary} onPress={() => setStep('skip')} />
            </View>
            {overdue && (
              <T size={12} color={colors.textSecondary}>
                إن اقترب موعد الجرعة التالية فلا تضاعف الجرعة؛ تخطَّ هذه وتابع جدولك.
              </T>
            )}
            <View style={{ height: 1, backgroundColor: colors.separator }} />
            <T size={12} weight="semibold" color={colors.textSecondary}>
              خيارات أخرى
            </T>
            <RowAction title="نفد المخزون" detail="سجّل النفاد وذكّرني بإعادة الصرف" icon="cube-outline" tint={colors.warning} onPress={confirmOutOfStock} />
            <RowAction title="أوقفت الدواء بأمر الطبيب" detail="يوقف الجرعات القادمة ويحفظ التاريخ والسبب" icon="hand-left-outline" tint={colors.alert} onPress={() => setStep('stop')} />
            <RowAction
              title="تفاصيل الدواء"
              detail="المخزون، الجدول، وسجل الالتزام"
              icon="information-circle-outline"
              tint={colors.primary}
              onPress={() => {
                onClose();
                router.push({ pathname: '/medication/[name]', params: { name: item.title } });
              }}
            />
          </>
        )}

        {step === 'snooze' && (
          <>
            <T size={14} weight="semibold">
              متى نذكّرك مجدداً؟
            </T>
            {item.snoozeCount > 0 && (
              <T size={12} color={colors.warning}>
                {item.snoozeCount === 1 ? 'أُجِّلت هذه الجرعة مرة.' : `أُجِّلت هذه الجرعة ${toArabicDigits(item.snoozeCount)} مرات.`}
              </T>
            )}
            <View style={{ gap: 10 }}>
              {snoozeOptions.map((option) => (
                <RowAction
                  key={option.minutes}
                  title={`بعد ${option.title}`}
                  detail={formatTime(new Date(Math.max(time.getTime(), now) + option.minutes * 60000))}
                  icon="time-outline"
                  tint={colors.warning}
                  onPress={() => finish(Haptics.NotificationFeedbackType.Success, () => snooze(item.id, option.minutes))}
                />
              ))}
            </View>
          </>
        )}

        {step === 'skip' && (
          <>
            <T size={14} weight="semibold">
              لماذا تتخطّى هذه الجرعة؟ (اختياري)
            </T>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {patientSkipReasons.map((reason) => (
                <Chip key={reason} title={skipReasonTitles[reason]} selected={skipReason === reason} tint={colors.textSecondary} onPress={() => setSkipReason(skipReason === reason ? null : reason)} />
              ))}
            </View>
            <T size={12} color={colors.textSecondary}>
              تُسجَّل الجرعة متخطاة في سجل الالتزام ولا تؤثر على الجرعات القادمة.
            </T>
            <PrimaryButton title="تخطّي هذه الجرعة" icon="play-skip-forward" tint={colors.textSecondary} height={52} onPress={() => finish(Haptics.NotificationFeedbackType.Warning, () => skip(item.id, skipReason ?? undefined))} />
          </>
        )}

        {step === 'stop' && (
          <>
            <View style={{ padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.alert + '14', gap: 4 }}>
              <T size={14} weight="semibold" color={colors.alert}>
                إيقاف {item.title} بأمر الطبيب
              </T>
              <T size={12} color={colors.textSecondary}>
                لن نذكّرك بجرعاته القادمة، وتُحذف من الجدول. يبقى الدواء وسجله في قائمة الأدوية مع تاريخ الإيقاف، ويمكنك استئنافه لاحقاً من صفحته.
              </T>
            </View>
            <T size={13} weight="semibold">
              ملاحظة (اختيارية): اسم الطبيب أو سبب الإيقاف
            </T>
            <TextInput
              value={stopNote}
              onChangeText={setStopNote}
              placeholder="مثال: د. أحمد – تغيير الخطة العلاجية"
              placeholderTextColor={colors.textSecondary}
              multiline
              textAlign="right"
              style={{
                minHeight: 72,
                padding: 12,
                borderRadius: metrics.innerRadius,
                backgroundColor: colors.field,
                color: colors.textPrimary,
                fontFamily: fonts.regular,
                fontSize: 15,
                textAlignVertical: 'top',
                writingDirection: 'rtl',
              }}
            />
            <PrimaryButton title="تأكيد الإيقاف" icon="hand-left" tint={colors.alert} height={52} onPress={confirmStop} />
          </>
        )}
      </ScrollView>
    </View>
  );
}

/** بلاطة إجراء كبيرة (نصف العرض) بأيقونة وعنوان وسطر توضيحي. */
function ActionTile({ title, detail, icon, tint, onPress }: { title: string; detail: string; icon: IconName; tint: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={`${title}، ${detail}`}
      style={({ pressed }) => ({ flex: 1, minHeight: 76, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: tint + '1A', gap: 4, opacity: pressed ? 0.8 : 1 })}
    >
      <Ionicons name={icon} size={22} color={tint} />
      <T weight="bold" size={15} color={tint}>
        {title}
      </T>
      <T size={11} color={colors.textSecondary}>
        {detail}
      </T>
    </Pressable>
  );
}

/** صف إجراء بعرض كامل وارتفاع لمس مريح. */
function RowAction({ title, detail, icon, tint, onPress }: { title: string; detail: string; icon: IconName; tint: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={`${title}، ${detail}`}
      style={({ pressed }) => ({ minHeight: 56, paddingHorizontal: 12, paddingVertical: 8, borderRadius: metrics.innerRadius, backgroundColor: colors.field, flexDirection: 'row', alignItems: 'center', gap: 12, opacity: pressed ? 0.8 : 1 })}
    >
      <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: tint + '1F', alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={18} color={tint} />
      </View>
      <View style={{ flex: 1, gap: 1 }}>
        <T weight="semibold" size={15}>
          {title}
        </T>
        <T size={12} color={colors.textSecondary}>
          {detail}
        </T>
      </View>
      <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
    </Pressable>
  );
}
