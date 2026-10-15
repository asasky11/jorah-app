import { Pressable, View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import type { BehaviorInsight, InsightSeverity } from '@/lib/insights';
import { useColors, type Colors } from '@/theme';

export function severityTint(severity: InsightSeverity, colors: Colors): string {
  return severity === 'urgent' ? colors.alert : severity === 'attention' ? colors.warning : colors.appointment;
}

/** بطاقة نمط واحد: الملاحظة، التفسير، الاقتراح، وزر الاعتماد أو الإخفاء (InsightCard في iOS). */
export function InsightCard({ insight, onApply, onDismiss }: { insight: BehaviorInsight; onApply: () => void; onDismiss: () => void }) {
  const colors = useColors();
  const tint = severityTint(insight.severity, colors);
  const hasAction = Boolean(insight.actionTitle);

  return (
    <View style={{ padding: 12, borderRadius: 16, backgroundColor: colors.field, borderWidth: 1, borderColor: tint + '59', gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
        <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={insight.icon} size={18} color="#fff" />
        </View>
        <View style={{ flex: 1, gap: 3 }}>
          <T weight="semibold" size={15}>
            {insight.title}
          </T>
          <T size={12} color={colors.textSecondary}>
            {insight.detail}
          </T>
        </View>
      </View>

      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8 }}>
        <Ionicons name="bulb" size={14} color={colors.warning} style={{ marginTop: 3 }} />
        <T size={13} style={{ flex: 1 }}>
          {insight.suggestion}
        </T>
      </View>

      <View style={{ flexDirection: 'row', gap: 8 }}>
        {hasAction && (
          <Pressable
            onPress={onApply}
            accessibilityRole="button"
            style={({ pressed }) => ({
              flex: 1,
              height: 40,
              borderRadius: 12,
              backgroundColor: colors.success,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              paddingHorizontal: 8,
              opacity: pressed ? 0.85 : 1,
            })}
          >
            <Ionicons name="checkmark-circle" size={15} color="#fff" />
            <T weight="bold" size={12} color="#fff" numberOfLines={1} style={{ flexShrink: 1 }}>
              {insight.actionTitle}
            </T>
          </Pressable>
        )}
        <Pressable
          onPress={onDismiss}
          accessibilityRole="button"
          style={({ pressed }) => ({
            ...(hasAction ? { width: 90 } : { flex: 1 }),
            height: 40,
            borderRadius: 12,
            backgroundColor: colors.field,
            alignItems: 'center',
            justifyContent: 'center',
            opacity: pressed ? 0.7 : 1,
          })}
        >
          <T weight="bold" size={12} color={colors.textSecondary}>
            {hasAction ? 'لاحقاً' : 'اطّلعت'}
          </T>
        </Pressable>
      </View>
    </View>
  );
}
