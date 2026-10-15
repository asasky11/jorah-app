import { Pressable, View } from 'react-native';

import { HeroValue, MetricRow } from '@/components/health/Pieces';
import { TrendChart } from '@/components/health/TrendChart';
import { Card, CardHeader, Divider, Ionicons, T, type IconName } from '@/components/ui';
import { formatVital, vitalLevel, vitalTitles, vitalUnits, type VitalEntry, type VitalKind } from '@/lib/vitals';
import { useColors } from '@/theme';

const icons: Record<VitalKind, IconName> = { bloodPressure: 'water', glucose: 'flask', weight: 'speedometer' };

/** بطاقة قياس يدوي: آخر قيمة كبيرة، رسم الاتجاه لآخر ١٤ قياساً، وآخر ٣ قياسات مع زر حذف. */
export function VitalTrendCard({ kind, entries, onDelete }: { kind: VitalKind; entries: VitalEntry[]; onDelete: (id: string) => void }) {
  const colors = useColors();
  const latest = entries[0];
  const level = latest ? vitalLevel(latest) : 'normal';
  const tint = level === 'high' ? colors.alert : level === 'elevated' ? colors.warning : kind === 'weight' ? colors.appointment : colors.success;
  const recent = [...entries].slice(0, 14).reverse();
  const labels = recent.map((e) => new Date(e.date).toLocaleDateString('ar', { day: 'numeric', month: 'short' }));

  return (
    <Card>
      <CardHeader title={vitalTitles[kind]} icon={icons[kind]} tint={tint} />
      {latest ? (
        <>
          <HeroValue value={formatVital(latest)} unit={vitalUnits[kind]} date={latest.date} tint={tint} />
          {level !== 'normal' && (
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingTop: 4 }}>
              <Ionicons name="warning" size={15} color={tint} />
              <MetricNote kind={kind} level={level} />
            </View>
          )}
          <Divider />
          <TrendChart
            series={
              kind === 'bloodPressure'
                ? [
                    { values: recent.map((e) => e.value), color: colors.alert },
                    { values: recent.map((e) => e.secondary ?? 0), color: colors.appointment },
                  ]
                : [{ values: recent.map((e) => e.value), color: tint }]
            }
            labels={labels}
          />
          <Divider />
          {entries.slice(0, 3).map((entry) => (
            <View key={entry.id} style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <View style={{ flex: 1 }}>
                <MetricRow icon="time-outline" title={entry.note || new Date(entry.date).toLocaleDateString('ar', { weekday: 'short', day: 'numeric', month: 'long' })} value={formatVital(entry)} unit={vitalUnits[kind]} date={entry.date} />
              </View>
              <Pressable accessibilityRole="button" accessibilityLabel="حذف القياس" onPress={() => onDelete(entry.id)} style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="trash-outline" size={18} color={colors.alert} />
              </Pressable>
            </View>
          ))}
        </>
      ) : (
        <MetricRow icon={icons[kind]} title="لا قياس بعد" value={null} />
      )}
    </Card>
  );
}

function MetricNote({ kind, level }: { kind: VitalKind; level: 'elevated' | 'high' }) {
  const colors = useColors();
  const text =
    kind === 'bloodPressure'
      ? level === 'high'
        ? 'قراءة خارج النطاق الآمن. إن تكررت أو صاحبها صداع أو دوخة تواصل مع الطبيب.'
        : 'الضغط مرتفع نسبياً. أعد القياس بعد راحة ٥ دقائق.'
      : level === 'high'
        ? 'سكر منخفض أو مرتفع جداً. اتبع تعليمات طبيبك وأعد القياس.'
        : 'السكر أعلى من المعتاد. راقب القراءات التالية.';
  return (
    <T size={12} color={level === 'high' ? colors.alert : colors.warning} style={{ flex: 1 }}>
      {text}
    </T>
  );
}
