import { Pressable, View } from 'react-native';

import { Card, CardHeader, Divider, Field, Ionicons, T } from '@/components/ui';
import { pointsText, type AssessmentAnswer, type AssessmentOption, type BodyMassBand } from '@/lib/assessments';
import { metrics, useColors } from '@/theme';

/** شريط التقدم في الاختبار (كبسولة). */
export function ProgressBar({ progress }: { progress: number }) {
  const colors = useColors();
  return (
    <View accessibilityElementsHidden style={{ height: 8, borderRadius: 4, backgroundColor: colors.field, overflow: 'hidden', flexDirection: 'row' }}>
      <View style={{ width: `${Math.max(3, Math.min(100, progress * 100))}%`, backgroundColor: colors.appointment, borderRadius: 4 }} />
    </View>
  );
}

/** كبسولة النقاط. */
export function PointsPill({ points, inverted }: { points: number; inverted?: boolean }) {
  const colors = useColors();
  return (
    <View style={{ paddingHorizontal: 9, paddingVertical: 3, borderRadius: 12, backgroundColor: inverted ? 'rgba(255,255,255,0.22)' : colors.appointment + '1F' }}>
      <T weight="bold" size={12} color={inverted ? '#fff' : colors.appointment}>
        {pointsText(points)}
      </T>
    </View>
  );
}

/** خيار إجابة كبير يعرض نقاطه كما في أداة وزارة الصحة. */
export function OptionButton({ option, isSelected, onPress }: { option: AssessmentOption; isSelected: boolean; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected: isSelected }}
      accessibilityValue={{ text: `${option.points} نقاط` }}
      onPress={onPress}
      style={({ pressed }) => ({
        minHeight: 60,
        paddingHorizontal: 16,
        borderRadius: metrics.innerRadius,
        backgroundColor: isSelected ? colors.appointment : colors.card,
        borderWidth: 1,
        borderColor: isSelected ? 'transparent' : colors.cardBorder,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        opacity: pressed ? 0.85 : 1,
        transform: [{ scale: pressed ? 0.98 : 1 }],
      })}
    >
      <Ionicons name={isSelected ? 'checkmark-circle' : 'ellipse-outline'} size={22} color={isSelected ? '#fff' : colors.textSecondary} />
      <T weight="semibold" size={15} color={isSelected ? '#fff' : colors.textPrimary} style={{ flex: 1 }}>
        {option.title}
      </T>
      <PointsPill points={option.points} inverted={isSelected} />
    </Pressable>
  );
}

/** إدخال الطول والوزن مع عرض مؤشر الكتلة والفئة ونقاطها فوراً. */
export function BodyMassInput({
  heightText,
  weightText,
  onHeightChange,
  onWeightChange,
  answer,
}: {
  heightText: string;
  weightText: string;
  onHeightChange: (text: string) => void;
  onWeightChange: (text: string) => void;
  bands: BodyMassBand[];
  answer: AssessmentAnswer | undefined;
}) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="الطول والوزن" icon="body-outline" tint={colors.appointment} />
      <View style={{ gap: 10 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <View style={{ flex: 1 }}>
            <Field icon="resize-outline" placeholder="الطول بالسنتيمتر (مثال: ١٦٥)" keyboardType="decimal-pad" value={heightText} onChangeText={onHeightChange} />
          </View>
          <T size={13} color={colors.textSecondary}>
            سم
          </T>
        </View>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <View style={{ flex: 1 }}>
            <Field icon="speedometer-outline" placeholder="الوزن بالكيلوغرام (مثال: ٨٠)" keyboardType="decimal-pad" value={weightText} onChangeText={onWeightChange} />
          </View>
          <T size={13} color={colors.textSecondary}>
            كغ
          </T>
        </View>
      </View>
      <Divider />
      {answer?.kind === 'bodyMass' ? (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={14}>
              {answer.bandTitle}
            </T>
            <T size={12} color={colors.textSecondary}>
              مؤشر كتلة الجسم {answer.bmi.toFixed(1)}
            </T>
          </View>
          <PointsPill points={answer.points} />
        </View>
      ) : (
        <T size={12} color={colors.textSecondary} style={{ minHeight: metrics.minTouch }}>
          فئات الوزن: أقل من ٢٥ طبيعي (0)، ٢٥ – ٢٩٫٩ زيادة وزن (نقطة)، ٣٠ – ٣٩٫٩ سمنة (نقطتان)، ٤٠ فأكثر سمنة مفرطة (٣ نقاط).
        </T>
      )}
    </Card>
  );
}
