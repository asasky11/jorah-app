import { View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import { courseEndTitle, isCourseFinished, isLowStock, isStoppedByDoctor, stockFraction, type MedicationInfo } from '@/lib/model';
import { useColors } from '@/theme';

/** شريط المخزون المتبقي مع العدد ولون يتغير عند اقتراب النفاد (StockBar في MedicationsView.swift). */
export function StockBar({ info }: { info: MedicationInfo }) {
  const colors = useColors();
  const finished = isCourseFinished(info);
  const out = info.remainingCount <= 0;
  const low = isLowStock(info);
  const tint = finished ? colors.textSecondary : out ? colors.alert : low ? colors.warning : colors.success;
  const title = finished ? courseEndTitle(info) : out ? 'نفدت العلبة' : low ? 'المخزون منخفض' : 'المخزون';
  return (
    <View style={{ gap: 6 }} accessibilityLabel={`${finished ? `${courseEndTitle(info)}، المتبقي` : 'المخزون'} ${info.remainingCount} من ${info.packageSize}`}>
      <View style={{ flexDirection: 'row', alignItems: 'center' }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5, flex: 1 }}>
          <Ionicons name={finished ? (isStoppedByDoctor(info) ? 'hand-left-outline' : 'ribbon-outline') : low ? 'warning' : 'cube-outline'} size={13} color={tint} />
          <T size={12} weight="semibold" color={tint}>
            {title}
          </T>
        </View>
        <T size={12} weight="bold">
          {info.remainingCount} / {info.packageSize}
        </T>
      </View>
      <View style={{ height: 6, borderRadius: 3, backgroundColor: colors.separator, overflow: 'hidden' }}>
        <View style={{ width: `${Math.max(2, Math.round(stockFraction(info) * 100))}%`, height: '100%', borderRadius: 3, backgroundColor: tint }} />
      </View>
    </View>
  );
}
