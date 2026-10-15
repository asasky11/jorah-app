import { useState } from 'react';
import { View, type LayoutChangeEvent } from 'react-native';
import Svg, { Circle, Line, Path } from 'react-native-svg';

import { T } from '@/components/ui';
import { useColors } from '@/theme';

export interface TrendSeries {
  /** القيم بالترتيب الزمني (الأقدم أولاً). */
  values: number[];
  color: string;
}

/** رسم اتجاه مبسّط (خط ونقاط) لآخر القياسات؛ يدعم سلسلتين (الانقباضي والانبساطي). */
export function TrendChart({ series, height = 110, labels }: { series: TrendSeries[]; height?: number; labels?: string[] }) {
  const colors = useColors();
  const [width, setWidth] = useState(0);
  const all = series.flatMap((s) => s.values);
  const count = Math.max(...series.map((s) => s.values.length), 0);

  if (count < 2) {
    return (
      <T size={12} color={colors.textSecondary} style={{ minHeight: 44 }}>
        سجّل قياسين على الأقل ليظهر الاتجاه.
      </T>
    );
  }

  const min = Math.min(...all);
  const max = Math.max(...all);
  const span = max - min || 1;
  const padX = 10;
  const padY = 10;
  const innerW = Math.max(width - padX * 2, 1);
  const innerH = height - padY * 2;
  const x = (i: number) => padX + (innerW * i) / (count - 1);
  const y = (v: number) => padY + innerH - ((v - min) / span) * innerH;

  return (
    <View onLayout={(e: LayoutChangeEvent) => setWidth(e.nativeEvent.layout.width)} style={{ gap: 4 }}>
      {width > 0 && (
        <Svg width={width} height={height}>
          {[0, 0.5, 1].map((t) => (
            <Line key={t} x1={padX} x2={width - padX} y1={padY + innerH * t} y2={padY + innerH * t} stroke={colors.separator} strokeWidth={1} />
          ))}
          {series.map((s, si) => {
            const d = s.values.map((v, i) => `${i === 0 ? 'M' : 'L'} ${x(i).toFixed(1)} ${y(v).toFixed(1)}`).join(' ');
            return (
              <Path key={si} d={d} stroke={s.color} strokeWidth={2.5} fill="none" strokeLinejoin="round" strokeLinecap="round" />
            );
          })}
          {series.map((s) => s.values.map((v, i) => <Circle key={`${s.color}-${i}`} cx={x(i)} cy={y(v)} r={3.5} fill={s.color} />))}
        </Svg>
      )}
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', paddingHorizontal: 4 }}>
        <T size={11} color={colors.textSecondary}>
          {labels?.[0] ?? ''}
        </T>
        <T size={11} color={colors.textSecondary}>
          {labels?.[labels.length - 1] ?? ''}
        </T>
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', paddingHorizontal: 4 }}>
        <T size={11} color={colors.textSecondary}>
          الأدنى {Number.isInteger(min) ? min : min.toFixed(1)}
        </T>
        <T size={11} color={colors.textSecondary}>
          الأعلى {Number.isInteger(max) ? max : max.toFixed(1)}
        </T>
      </View>
    </View>
  );
}
