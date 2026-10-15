import { useState } from 'react';
import { View } from 'react-native';
import Svg, { Line, Rect, Text as SvgText } from 'react-native-svg';

import { T } from '@/components/ui';
import type { DailyAdherencePoint } from '@/lib/insights';
import { fonts, useColors } from '@/theme';

/** أعمدة الالتزام اليومي لآخر سبعة أيام (نسبة الجرعات المتناولة من المستحقة). */
export function AdherenceChart({ points, height = 120 }: { points: DailyAdherencePoint[]; height?: number }) {
  const colors = useColors();
  const [width, setWidth] = useState(0);
  const labelHeight = 22;
  const chartHeight = height - labelHeight;
  const slot = points.length ? width / points.length : 0;
  const barWidth = Math.max(8, Math.min(28, slot * 0.55));

  return (
    <View style={{ gap: 6 }} onLayout={(e) => setWidth(e.nativeEvent.layout.width)}>
      {width > 0 && (
        <Svg width={width} height={height}>
          {[0.5, 1].map((level) => (
            <Line key={level} x1={0} x2={width} y1={chartHeight * (1 - level) + 2} y2={chartHeight * (1 - level) + 2} stroke={colors.separator} strokeWidth={1} strokeDasharray="3 4" />
          ))}
          {points.map((point, index) => {
            // في RTL يُرسم أقدم يوم على اليمين.
            const x = width - (index + 1) * slot + (slot - barWidth) / 2;
            const ratio = point.due ? point.taken / point.due : 0;
            const barHeight = Math.max(point.due ? 4 : 2, (chartHeight - 4) * ratio);
            const fill = !point.due ? colors.separator : ratio >= 0.8 ? colors.success : ratio >= 0.5 ? colors.warning : colors.alert;
            return (
              <Rect key={point.day.toDateString()} x={x} y={chartHeight - barHeight} width={barWidth} height={barHeight} rx={4} fill={fill} opacity={point.due ? 1 : 0.6} />
            );
          })}
          {points.map((point, index) => (
            <SvgText
              key={`label-${point.day.toDateString()}`}
              x={width - index * slot - slot / 2}
              y={height - 4}
              fontSize={11}
              fontFamily={fonts.regular}
              fill={colors.textSecondary}
              textAnchor="middle"
            >
              {point.day.toLocaleDateString('ar', { weekday: 'short' })}
            </SvgText>
          ))}
        </Svg>
      )}
      <T size={11} color={colors.textSecondary}>
        كل عمود يمثل نسبة الجرعات المتناولة من المستحقة في ذلك اليوم.
      </T>
    </View>
  );
}
