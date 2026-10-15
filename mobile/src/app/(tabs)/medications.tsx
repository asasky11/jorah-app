import { useMemo } from 'react';
import { Alert, Platform, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { AddButton } from '@/components/AddButton';
import { Card, EmptyState, Ionicons, PillIcon, T } from '@/components/ui';
import { formatTime, instructionTitles, type MedicationInfo } from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** تبويب الأدوية: بطاقة لكل دواء بشكل الحبة، التعليمات، الجرعة القادمة، والمخزون المتبقي. */
export default function Medications() {
  const colors = useColors();
  const { snapshot } = useStore();
  const medications = useMemo(() => [...snapshot.medications].sort((a, b) => a.name.localeCompare(b.name, 'ar')), [snapshot.medications]);

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      <View style={{ paddingHorizontal: metrics.screenMargin, paddingVertical: 12 }}>
        <T weight="bold" size={24}>
          الأدوية
        </T>
        <T size={13} color={colors.textSecondary}>
          {medications.length ? `${medications.length} أدوية في جدولك` : 'لم تُضف أدوية بعد'}
        </T>
      </View>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 0, gap: metrics.cardSpacing, paddingBottom: 96 }}>
        {medications.length === 0 ? (
          <Card>
            <EmptyState icon="medkit-outline" title="لا توجد أدوية" detail="اضغط + لإضافة دوائك الأول بشكله ولونه ومواعيده." />
          </Card>
        ) : (
          medications.map((medication) => <MedicationCard key={medication.name} medication={medication} />)
        )}
      </ScrollView>
      <AddButton />
    </SafeAreaView>
  );
}

function MedicationCard({ medication }: { medication: MedicationInfo }) {
  const colors = useColors();
  const { snapshot, deleteMedication } = useStore();
  const now = useNow();
  const next = useMemo(
    () =>
      snapshot.items
        .filter((item) => item.type === 'medication' && item.title === medication.name && item.status === 'pending' && new Date(item.time).getTime() > now)
        .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime())[0],
    [snapshot.items, medication.name, now]
  );
  const fraction = medication.packageSize > 0 ? medication.remainingCount / medication.packageSize : 0;
  const isLow = medication.remainingCount <= medication.lowStockThreshold;
  const stockTint = medication.remainingCount === 0 ? colors.alert : isLow ? colors.warning : colors.success;

  const confirmDelete = () => {
    const message = `ستُحذف بطاقة ${medication.name} وجرعاته القادمة. يبقى سجل الجرعات السابقة.`;
    if (Platform.OS === 'web') {
      if (window.confirm(message)) deleteMedication(medication.name);
      return;
    }
    Alert.alert('حذف الدواء؟', message, [
      { text: 'تراجع', style: 'cancel' },
      { text: 'حذف', style: 'destructive', onPress: () => deleteMedication(medication.name) },
    ]);
  };

  return (
    <Card>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <View style={{ width: 56, height: 56, borderRadius: 16, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
          <PillIcon shape={medication.shape} color={medication.color} size={46} />
        </View>
        <View style={{ flex: 1, gap: 2 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            <T weight="bold" size={17}>
              {medication.name}
            </T>
            {medication.isCritical && <Ionicons name="alert-circle" size={16} color={colors.alert} accessibilityLabel="دواء حرج" />}
          </View>
          <T size={13} color={colors.textSecondary}>
            {[medication.dosage, medication.instruction !== 'none' ? instructionTitles[medication.instruction] : null].filter(Boolean).join(' • ') || 'بدون تفاصيل'}
          </T>
        </View>
        <Pressable onPress={confirmDelete} hitSlop={10} accessibilityLabel={`حذف ${medication.name}`}>
          <Ionicons name="trash-outline" size={20} color={colors.textSecondary} />
        </Pressable>
      </View>

      <View style={{ marginTop: 14, gap: 6 }}>
        <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
          <T size={12} color={colors.textSecondary}>
            المتبقي في العلبة
          </T>
          <T size={12} weight="bold" color={stockTint}>
            {medication.remainingCount} من {medication.packageSize}
          </T>
        </View>
        <View style={{ height: 6, borderRadius: 3, backgroundColor: colors.separator, overflow: 'hidden' }}>
          <View style={{ width: `${Math.round(fraction * 100)}%`, height: '100%', backgroundColor: stockTint }} />
        </View>
      </View>

      {next && (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, marginTop: 12 }}>
          <Ionicons name="alarm-outline" size={15} color={colors.success} />
          <T size={13} color={colors.success} weight="semibold">
            الجرعة القادمة: {new Date(next.time).toLocaleDateString('ar', { weekday: 'long' })} {formatTime(new Date(next.time))}
          </T>
        </View>
      )}
    </Card>
  );
}
