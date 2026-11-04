import { useEffect } from 'react';
import { Pressable, View } from 'react-native';

import { Ionicons, T, type IconName } from '@/components/ui';
import { doseActionTitle, useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * شريط تأكيد قصير بعد أي إجراء على جرعة (DoseActionToast في iOS)، مع زر «تراجع» يعمل لست ثوانٍ
 * ثم يختفي. يُثبَّت أسفل الشاشة فوق شريط التبويبات.
 */
export function DoseActionToast({ bottom = 0 }: { bottom?: number }) {
  const colors = useColors();
  const { lastDoseAction, undoLastDoseAction, clearLastDoseAction } = useStore();

  useEffect(() => {
    if (!lastDoseAction) return;
    const timer = setTimeout(clearLastDoseAction, 6000);
    return () => clearTimeout(timer);
  }, [lastDoseAction, clearLastDoseAction]);

  if (!lastDoseAction) return null;
  const tint =
    lastDoseAction.kind === 'taken' ? colors.success : lastDoseAction.kind === 'snoozed' ? colors.warning : lastDoseAction.kind === 'stopped' ? colors.alert : colors.textSecondary;
  const icon: IconName =
    lastDoseAction.kind === 'taken'
      ? 'checkmark-circle'
      : lastDoseAction.kind === 'snoozed'
        ? 'alarm'
        : lastDoseAction.kind === 'stopped'
          ? 'hand-left'
          : lastDoseAction.kind === 'outOfStock'
            ? 'cube'
            : 'play-skip-forward-circle';

  return (
    <View
      accessibilityLiveRegion="polite"
      style={{
        position: 'absolute',
        start: metrics.screenMargin,
        end: metrics.screenMargin,
        bottom,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 10,
        paddingHorizontal: 14,
        paddingVertical: 10,
        borderRadius: 18,
        backgroundColor: colors.card,
        borderWidth: 1,
        borderColor: colors.cardBorder,
        shadowColor: '#000',
        shadowOpacity: 0.12,
        shadowRadius: 12,
        shadowOffset: { width: 0, height: 4 },
        elevation: 6,
      }}
    >
      <Ionicons name={icon} size={22} color={tint} />
      <T size={14} weight="semibold" style={{ flex: 1 }} numberOfLines={2}>
        {doseActionTitle(lastDoseAction)}
      </T>
      <Pressable onPress={undoLastDoseAction} accessibilityRole="button" style={{ height: 36, paddingHorizontal: 12, borderRadius: 18, backgroundColor: colors.tint + '1F', justifyContent: 'center' }}>
        <T weight="bold" size={14} color={colors.tint}>
          تراجع
        </T>
      </Pressable>
    </View>
  );
}
