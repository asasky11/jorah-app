import { View } from 'react-native';

import { ProgressRing, T } from '@/components/ui';
import type { AssessmentLevel } from '@/lib/assessments';
import { useColors, type Colors } from '@/theme';

/** لون مستوى الخطر: منخفض أخضر، متوسط أصفر، مرتفع أحمر. */
export function levelTint(level: AssessmentLevel, colors: Colors): string {
  switch (level) {
    case 'low':
      return colors.success;
    case 'elevated':
      return colors.warning;
    case 'high':
      return colors.alert;
  }
}

/** دائرة الدرجة الملوّنة بمستوى الخطر، مشتركة بين القائمة وشاشة النتيجة. */
export function ScoreBadge({ score, maxScore, level, size = 44 }: { score: number; maxScore: number; level: AssessmentLevel; size?: number }) {
  const colors = useColors();
  const tint = levelTint(level, colors);
  return (
    <View accessible accessibilityLabel={`الدرجة ${score} من ${maxScore}`}>
      <ProgressRing progress={maxScore > 0 ? score / maxScore : 0} size={size} stroke={Math.max(3, size * 0.09)} color={tint}>
        <T weight="bold" size={size * 0.36} color={tint} center style={{ lineHeight: size * 0.44 }}>
          {score}
        </T>
        {size > 60 && (
          <T weight="semibold" size={Math.max(10, size * 0.11)} color={colors.textSecondary} center>
            من {maxScore}
          </T>
        )}
      </ProgressRing>
    </View>
  );
}
