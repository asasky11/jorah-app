import { useState } from 'react';
import { ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Card, CardHeader, Chip, Field, PrimaryButton, T } from '@/components/ui';
import { ageGroupTitles, conditionTitles, type AgeGroup, type ChronicCondition } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** إعداد الملف الطبي بعد أول دخول: الاسم، الفئة العمرية، الأمراض المزمنة. */
export default function ProfileSetup() {
  const colors = useColors();
  const { account, saveProfile } = useStore();
  const [name, setName] = useState(account?.isGuest ? '' : (account?.displayName ?? ''));
  const [ageGroup, setAgeGroup] = useState<AgeGroup>('from40To59');
  const [conditions, setConditions] = useState<ChronicCondition[]>([]);

  const toggle = (condition: ChronicCondition) =>
    setConditions((current) => (current.includes(condition) ? current.filter((c) => c !== condition) : [...current, condition]));

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }}>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled">
        <View style={{ gap: 6, paddingVertical: 8 }}>
          <T weight="bold" size={24}>
            ملفك الطبي
          </T>
          <T color={colors.textSecondary}>معلومات بسيطة تساعدنا على تنظيم جرعاتك وتنبيهك بما يناسبك.</T>
        </View>

        <Card>
          <CardHeader title="الهوية" icon="person" tint={colors.tint} />
          <Field icon="text-outline" placeholder="الاسم" value={name} onChangeText={setName} />
        </Card>

        <Card>
          <CardHeader title="الفئة العمرية" icon="calendar" tint={colors.appointment} />
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            {(Object.keys(ageGroupTitles) as AgeGroup[]).map((group) => (
              <Chip key={group} title={ageGroupTitles[group]} selected={ageGroup === group} onPress={() => setAgeGroup(group)} />
            ))}
          </View>
        </Card>

        <Card>
          <CardHeader title="الأمراض المزمنة" icon="medkit" tint={colors.alert} />
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            {(Object.keys(conditionTitles) as ChronicCondition[]).map((condition) => (
              <Chip key={condition} title={conditionTitles[condition]} selected={conditions.includes(condition)} onPress={() => toggle(condition)} tint={colors.alert} />
            ))}
          </View>
        </Card>
      </ScrollView>

      <View style={{ padding: metrics.screenMargin }}>
        <PrimaryButton
          title="حفظ وابدأ"
          icon="checkmark"
          disabled={!name.trim()}
          onPress={() => saveProfile({ name: name.trim(), ageGroup, conditions })}
        />
      </View>
    </SafeAreaView>
  );
}
