import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { FlatList, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { InteractionsList, DrugLookupRow, useCatalogVersion } from '@/components/medications/ClinicalProfileCard';
import { CenteredModal } from '@/components/profile/ProfileForms';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Field, Ionicons, PrimaryButton, T } from '@/components/ui';
import {
  allEntries, contextWarnings, drugClassTitles, entryFor, interactions as drugInteractions, matches, normalizedKey, severityRank, timingTitles,
  type DrugClass, type DrugEntry,
} from '@/lib/drugCatalog';
import { commonEffectsOf, useSideEffectProfile } from '@/lib/drugSideEffects';
import { isHeatSensitive } from '@/lib/heatAlert';
import { instructionTitles, toArabicDigits } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * كتالوج الأدوية الذكي (Views/Medications/DrugCatalogView.swift في iOS): بحث متسامح مع الأخطاء الإملائية، تصفية بالفئة،
 * وبطاقة لكل دواء بتوقيته وتعارضه مع أدوية المريض وتنبيهات ملفه. إن لم يجد البحث شيئاً يبحث في المصادر الرسمية.
 */
export default function DrugCatalogScreen() {
  const colors = useColors();
  const { snapshot } = useStore();
  const version = useCatalogVersion();
  const [query, setQuery] = useState('');
  const [selectedClass, setSelectedClass] = useState<DrugClass | null>(null);
  const [opened, setOpened] = useState<DrugEntry | null>(null);
  const trimmed = query.trim();

  const myIngredients = useMemo(
    () => new Set(snapshot.medications.map((m) => entryFor(m.name)?.latinIngredient).filter((x): x is string => Boolean(x))),
    [snapshot.medications]
  );

  const results = useMemo(() => {
    void version;
    let list: DrugEntry[];
    if (!trimmed) {
      list = [...allEntries()].sort((a, b) => a.ingredient.localeCompare(b.ingredient, 'ar'));
    } else {
      const key = normalizedKey(trimmed);
      list = matches(trimmed, 60).map((m) => m.entry);
      // يضاف ما يطابق المادة الفعالة أو اسم الفئة ولو لم تتطابق أسماؤه التجارية.
      for (const entry of allEntries()) {
        if (list.some((e) => e.latinIngredient === entry.latinIngredient)) continue;
        if ([entry.ingredient, entry.latinIngredient, drugClassTitles[entry.drugClass]].some((text) => normalizedKey(text).includes(key))) list.push(entry);
      }
    }
    return selectedClass ? list.filter((e) => e.drugClass === selectedClass) : list;
  }, [trimmed, selectedClass, version]);

  const classCounts = useMemo(() => {
    void version;
    const counts = new Map<DrugClass, number>();
    for (const entry of allEntries()) counts.set(entry.drugClass, (counts.get(entry.drugClass) ?? 0) + 1);
    return [...counts.entries()].sort((a, b) => b[1] - a[1] || drugClassTitles[a[0]].localeCompare(drugClassTitles[b[0]], 'ar'));
  }, [version]);

  type Row = { kind: 'header'; title: string; tint: string } | { kind: 'entry'; entry: DrugEntry; isMine: boolean };
  const mine = results.filter((e) => myIngredients.has(e.latinIngredient));
  const others = results.filter((e) => !myIngredients.has(e.latinIngredient));
  const data: Row[] = [
    ...(mine.length ? [{ kind: 'header', title: 'في أدويتي', tint: colors.success } as Row, ...mine.map((entry): Row => ({ kind: 'entry', entry, isMine: true }))] : []),
    ...(others.length
      ? [
          { kind: 'header', title: trimmed ? `نتائج البحث (${toArabicDigits(others.length)})` : `كل الأدوية (${toArabicDigits(others.length)})`, tint: colors.primary } as Row,
          ...others.map((entry): Row => ({ kind: 'entry', entry, isMine: false })),
        ]
      : []),
  ];

  const brandsLine = (entry: DrugEntry) =>
    entry.brands.filter((b) => normalizedKey(b) !== normalizedKey(entry.ingredient)).slice(0, 3).join(' · ');

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={[]}>
      <ScreenHeader title="كتالوج الأدوية الذكي" onBack={() => router.back()} />
      <FlatList
        data={data}
        keyExtractor={(item, index) => (item.kind === 'header' ? `h-${item.title}-${index}` : item.entry.latinIngredient)}
        keyboardShouldPersistTaps="handled"
        contentContainerStyle={{ padding: metrics.screenMargin, gap: 10 }}
        ListHeaderComponent={
          <View style={{ gap: 10 }}>
            <Field icon="search" placeholder="اسم الدواء أو مادته الفعالة أو فئته" value={query} onChangeText={setQuery} autoCapitalize="none" autoCorrect={false} />
            <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8 }}>
              <Chip title="الكل" selected={selectedClass === null} onPress={() => setSelectedClass(null)} tint={colors.primary} />
              {classCounts.map(([drugClass, count]) => (
                <Chip key={drugClass} title={`${drugClassTitles[drugClass]} · ${toArabicDigits(count)}`} selected={selectedClass === drugClass} onPress={() => setSelectedClass(selectedClass === drugClass ? null : drugClass)} tint={colors.primary} />
              ))}
            </ScrollView>
          </View>
        }
        ListEmptyComponent={
          <View style={{ alignItems: 'center', gap: 10, paddingVertical: 24 }}>
            <Ionicons name="search-circle-outline" size={40} color={colors.textSecondary} />
            <T weight="semibold" size={15}>{trimmed ? `لم نجد «${trimmed}» في الكتالوج` : 'لا أدوية في هذه الفئة.'}</T>
            {trimmed ? <View style={{ alignSelf: 'stretch' }}><DrugLookupRow name={trimmed} /></View> : null}
          </View>
        }
        renderItem={({ item }) =>
          item.kind === 'header' ? (
            <T weight="bold" size={14} color={item.tint} style={{ paddingTop: 6 }}>{item.title}</T>
          ) : (
            <Pressable accessibilityRole="button" onPress={() => setOpened(item.entry)}>
              <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12 }}>
                <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: (item.isMine ? colors.success : colors.primary) + '1F', alignItems: 'center', justifyContent: 'center' }}>
                  <Ionicons name={item.isMine ? 'checkmark-circle' : 'medkit-outline'} size={22} color={item.isMine ? colors.success : colors.primary} />
                </View>
                <View style={{ flex: 1, gap: 2 }}>
                  <T weight="bold" size={14}>{item.entry.ingredient}</T>
                  <T size={12} color={colors.textSecondary}>{drugClassTitles[item.entry.drugClass]}{item.entry.isLearned ? ' · أُضيف بالتعرف الذكي' : ''}</T>
                  {brandsLine(item.entry) ? <T size={11} color={colors.textSecondary} numberOfLines={1}>{brandsLine(item.entry)}</T> : null}
                </View>
                <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
              </Card>
            </Pressable>
          )
        }
      />
      {opened ? (
        <DrugDetailModal
          entry={opened}
          isMine={myIngredients.has(opened.latinIngredient)}
          otherNames={snapshot.medications.map((m) => m.name).filter((n) => entryFor(n)?.latinIngredient !== opened.latinIngredient)}
          profile={snapshot.profile}
          hasMedications={snapshot.medications.length > 0}
          onDismiss={() => setOpened(null)}
        />
      ) : null}
    </SafeAreaView>
  );
}

function DrugDetailModal({ entry, isMine, otherNames, profile, hasMedications, onDismiss }: {
  entry: DrugEntry;
  isMine: boolean;
  otherNames: string[];
  profile: Parameters<typeof contextWarnings>[1];
  hasMedications: boolean;
  onDismiss: () => void;
}) {
  const colors = useColors();
  const { profile: sideEffects } = useSideEffectProfile(entry.latinIngredient);
  const warnings = [...drugInteractions(entry.latinIngredient, otherNames), ...contextWarnings(entry.latinIngredient, profile)].sort((a, b) => severityRank[b.severity] - severityRank[a.severity]);
  const effects = sideEffects ? commonEffectsOf(sideEffects).slice(0, 8) : [];
  const brands = entry.brands.filter((b) => normalizedKey(b) !== normalizedKey(entry.ingredient)).slice(0, 10);
  const line = (title: string, value: string) => (
    <View key={title} style={{ flexDirection: 'row', gap: 10, paddingVertical: 3 }}>
      <T size={13} color={colors.textSecondary} style={{ width: 96 }}>{title}</T>
      <T size={13} weight="semibold" style={{ flex: 1 }}>{value}</T>
    </View>
  );

  return (
    <CenteredModal visible title={entry.ingredient} onDismiss={onDismiss}>
      <Card>
        <CardHeader title="الدواء" icon="medkit" tint={colors.primary} />
        {line('الاسم العلمي', entry.latinIngredient)}
        {line('الفئة', drugClassTitles[entry.drugClass])}
        {isMine ? <T size={13} weight="semibold" color={colors.success}>ضمن أدويتك الحالية</T> : null}
        {brands.length ? <T size={12} color={colors.textSecondary}>أسماء تجارية: {brands.join('، ')}</T> : null}
      </Card>

      <Card>
        <CardHeader title="كيف يُؤخذ؟" icon="time" tint={colors.success} />
        {line('الوقت المناسب', timingTitles[entry.timing])}
        {entry.defaultInstruction !== 'none' ? line('طريقة التناول', instructionTitles[entry.defaultInstruction]) : null}
        {entry.patientTip ? <T size={13}>{entry.patientTip}</T> : null}
        {entry.caregiverNote ? <T size={12} color={colors.textSecondary}>{entry.caregiverNote}</T> : null}
      </Card>

      <Card>
        <CardHeader title="تنبيهات تخصّك" icon="shield-checkmark" tint={warnings.length ? colors.alert : colors.success} />
        <InteractionsList interactions={warnings} emptyText={hasMedications ? 'لا تعارض معروفاً مع أدويتك الحالية في الكتالوج.' : 'أضف أدويتك ليُفحص التعارض معها.'} />
      </Card>

      {isHeatSensitive(entry.drugClass) ? (
        <Card>
          <CardHeader title="الحر والجفاف" icon="thermometer" tint={colors.warning} />
          <T size={13} color={colors.textSecondary}>
            هذا الدواء قد يزيد خطر الجفاف والدوار عند الحر الشديد. فعّل «تنبيه الحر قبل الجرعة» من الإعدادات ليصلك تنبيه قبل الجرعة بنصف ساعة عند بلوغ الحرارة ٤٠°م.
          </T>
        </Card>
      ) : null}

      {effects.length ? (
        <Card>
          <CardHeader title="الأعراض الجانبية الشائعة" icon="medical" tint={colors.warning} />
          <T size={13}>{effects.map((e) => e.titleAr).join('، ')}</T>
        </Card>
      ) : null}

      <T size={11} color={colors.textSecondary} center>المعلومات للتوعية ولا تغني عن الطبيب أو الصيدلي.</T>
      {!isMine ? (
        <PrimaryButton
          title="إضافة إلى أدويتي"
          icon="add"
          tint={colors.success}
          onPress={() => {
            onDismiss();
            setTimeout(() => router.push({ pathname: '/add-medication', params: { prefill: entry.ingredient } }), 150);
          }}
        />
      ) : null}
    </CenteredModal>
  );
}
