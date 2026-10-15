import { Pressable, View } from 'react-native';
import Svg, { Circle, Line, Path, Rect } from 'react-native-svg';

import { T } from '@/components/ui';
import { colorTitles, shapeTitles, type PillColor, type PillShape } from '@/lib/model';
import { metrics, pillColors, useColors } from '@/theme';

const BORDER = 'rgba(0,0,0,0.15)';
const SCORE = 'rgba(0,0,0,0.12)';

/** رسم حبة الدواء بشكلها ولونها ليتعرف عليها المستخدم بصرياً (Views/Medications/PillVisual.swift). */
export function PillVisual({ shape, color, size = 40 }: { shape: PillShape; color: PillColor; size?: number }) {
  const fill = pillColors[color] ?? pillColors.white;
  const s = size;
  const c = s / 2;
  let body: React.ReactNode;
  switch (shape) {
    case 'oval': {
      const h = s * 0.55;
      body = (
        <>
          <Rect x={0.5} y={(s - h) / 2} width={s - 1} height={h} rx={h / 2} fill={fill} stroke={BORDER} strokeWidth={1} />
        </>
      );
      break;
    }
    case 'tablet': {
      const w = s * 0.9;
      const o = (s - w) / 2;
      body = (
        <>
          <Rect x={o} y={o} width={w} height={w} rx={s * 0.2} fill={fill} stroke={BORDER} strokeWidth={1} />
          <Line x1={c - s * 0.325} y1={c} x2={c + s * 0.325} y2={c} stroke={SCORE} strokeWidth={1.5} />
        </>
      );
      break;
    }
    case 'capsule': {
      const h = s * 0.5;
      const y = (s - h) / 2;
      const r = h / 2;
      body = (
        <>
          <Path d={`M${c} ${y} H${s - r} A${r} ${r} 0 0 1 ${s - r} ${y + h} H${c} Z`} fill="#F2F2F2" />
          <Path d={`M${c} ${y} H${r} A${r} ${r} 0 0 0 ${r} ${y + h} H${c} Z`} fill={fill} />
          <Rect x={0.5} y={y} width={s - 1} height={h} rx={r} fill="none" stroke={BORDER} strokeWidth={1} />
        </>
      );
      break;
    }
    default:
      body = (
        <>
          <Circle cx={c} cy={c} r={c - 0.5} fill={fill} stroke={BORDER} strokeWidth={1} />
          <Line x1={c - s * 0.35} y1={c} x2={c + s * 0.35} y2={c} stroke={SCORE} strokeWidth={1.5} />
        </>
      );
  }
  return (
    <View
      accessibilityElementsHidden
      importantForAccessibility="no-hide-descendants"
      style={{ width: s, height: s, shadowColor: '#000', shadowOpacity: 0.15, shadowRadius: 3, shadowOffset: { width: 0, height: 2 }, elevation: 2 }}
    >
      <Svg width={s} height={s}>{body}</Svg>
    </View>
  );
}

/** منتقي شكل ولون الحبة: معاينة كبيرة، صف أشكال ثم صف ألوان. */
export function PillPicker({ shape, color, onShape, onColor }: { shape: PillShape; color: PillColor; onShape: (s: PillShape) => void; onColor: (c: PillColor) => void }) {
  const colors = useColors();
  return (
    <View style={{ gap: 14, alignItems: 'stretch' }}>
      <View style={{ alignItems: 'center', paddingTop: 4 }}>
        <PillVisual shape={shape} color={color} size={64} />
      </View>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {(Object.keys(shapeTitles) as PillShape[]).map((option) => {
          const selected = option === shape;
          return (
            <Pressable
              key={option}
              onPress={() => onShape(option)}
              accessibilityRole="button"
              accessibilityLabel={shapeTitles[option]}
              accessibilityState={{ selected }}
              style={{ flex: 1, height: 56, borderRadius: 12, alignItems: 'center', justifyContent: 'center', gap: 4, backgroundColor: selected ? colors.primary : colors.field }}
            >
              <PillVisual shape={option} color={color} size={26} />
              <T size={11} weight="semibold" color={selected ? '#fff' : colors.textSecondary}>
                {shapeTitles[option]}
              </T>
            </Pressable>
          );
        })}
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
        {(Object.keys(colorTitles) as PillColor[]).map((option) => {
          const selected = option === color;
          return (
            <Pressable
              key={option}
              onPress={() => onColor(option)}
              accessibilityRole="button"
              accessibilityLabel={colorTitles[option]}
              accessibilityState={{ selected }}
              style={{ width: metrics.minTouch, height: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}
            >
              <View style={{ width: 38, height: 38, borderRadius: 19, borderWidth: selected ? 3 : 0, borderColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
                <View style={{ width: 30, height: 30, borderRadius: 15, backgroundColor: pillColors[option], borderWidth: 1, borderColor: BORDER }} />
              </View>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}
