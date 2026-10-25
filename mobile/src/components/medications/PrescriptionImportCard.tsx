import { useState } from 'react';
import { Alert, Modal, Pressable, ScrollView, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { ImageTextButtons, imageTextFailureMessage } from '@/components/ImageTextButtons';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, T } from '@/components/ui';
import { defaultTimes, toArabicDigits } from '@/lib/model';
import { extractMedications, type ExtractedMedication } from '@/lib/prescriptionImport';
import { useStore } from '@/lib/store';
import { fonts, metrics, useColors } from '@/theme';

/**
 * بطاقة استيراد الأدوية من وصفة (Views/Medications/PrescriptionImportCard.swift): الصق نص الوصفة أو
 * صوّرها أو ارفع صورة شاشة لها، فيتعرّف جرعة على الأدوية المعروفة في الكتالوج ويعرضها لتُضاف دفعة واحدة.
 */
export function PrescriptionImportCard() {
  const colors = useColors();
  const [visible, setVisible] = useState(false);
  return (
    <Card>
      <CardHeader title="استيراد من وصفة" icon="document-text-outline" tint={colors.primary} />
      <T size={13} color={colors.textSecondary} style={{ marginBottom: 10 }}>
        الصق نص الوصفة أو صوّرها أو ارفع صورة شاشة لها، ويفرز جرعة الأدوية المعروفة منها تلقائياً.
      </T>
      <PrimaryButton title="استيراد الآن" icon="sparkles" tint={colors.primary} height={48} onPress={() => setVisible(true)} />
      <PrescriptionImportWindow visible={visible} onDismiss={() => setVisible(false)} />
    </Card>
  );
}

/**
 * نافذة الاستيراد: حقل لصق النص، زرّا تصوير الوصفة أو رفع صورتها (تُقرأ نصاً على الجهاز)، ثم قائمة
 * الأدوية المكتشفة بثقة ليختار المستخدم ما يريد إضافته.
 */
function PrescriptionImportWindow({ visible, onDismiss }: { visible: boolean; onDismiss: () => void }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { addMedication } = useStore();
  const [text, setText] = useState('');
  const [hasAnalyzed, setHasAnalyzed] = useState(false);
  const [extracted, setExtracted] = useState<ExtractedMedication[]>([]);
  const [selected, setSelected] = useState<Set<string>>(new Set());

  const reset = () => {
    setText('');
    setHasAnalyzed(false);
    setExtracted([]);
    setSelected(new Set());
  };

  const close = () => {
    reset();
    onDismiss();
  };

  const analyze = (source = text) => {
    const found = extractMedications(source);
    setExtracted(found);
    setSelected(new Set(found.map((item) => item.id)));
    setHasAnalyzed(true);
  };

  /** نص الصورة يُضاف إلى الحقل القابل للتعديل ثم يُحلَّل مباشرة. */
  const appendRecognized = (recognized: string) => {
    const merged = text.trim() ? `${text}\n${recognized}` : recognized;
    setText(merged);
    analyze(merged);
  };

  const toggle = (id: string) =>
    setSelected((current) => {
      const next = new Set(current);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });

  /** يسجّل كل دواء محدد ببطاقته الافتراضية، ويجدول جرعاته اليومية بعدد المرات المستخرج من النص. */
  const addSelected = () => {
    extracted
      .filter((item) => selected.has(item.id))
      .forEach((item) => {
        addMedication({
          name: item.name,
          dosage: '',
          shape: 'round',
          color: 'white',
          instruction: item.match.entry.defaultInstruction,
          isCritical: false,
          times: defaultTimes(item.dosesPerDay),
          rule: { kind: 'daily' },
        });
      });
    close();
  };

  const canAnalyze = text.trim().length > 0;
  const count = selected.size;

  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={close}>
      <View style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.4)', justifyContent: 'center', padding: metrics.screenMargin, direction: 'rtl' }}>
        <View style={{ backgroundColor: colors.background, borderRadius: metrics.cardRadius, overflow: 'hidden', maxHeight: '92%', paddingBottom: Math.max(insets.bottom, 8) }}>
          <View style={{ marginTop: -insets.top }}>
            <ScreenHeader title="استيراد من وصفة" backIcon="close" onBack={close} />
          </View>
          <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 4, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled">
            <Card>
              <CardHeader title="نص الوصفة" icon="document-text-outline" tint={colors.appointment} />
              <TextInput
                value={text}
                onChangeText={setText}
                multiline
                textAlignVertical="top"
                placeholder="الصق نص الوصفة هنا، أو صوّرها، أو ارفع صورة شاشة لها"
                placeholderTextColor={colors.textSecondary}
                accessibilityLabel="نص الوصفة"
                style={{ minHeight: 120, borderRadius: metrics.innerRadius, backgroundColor: colors.field, padding: 12, fontFamily: fonts.regular, fontSize: 15, color: colors.textPrimary }}
              />
              <Divider />
              <ImageTextButtons
                cameraTitle="تصوير الوصفة"
                libraryTitle="صورة شاشة الوصفة"
                busyText="جارٍ تحليل الصورة…"
                tint={colors.appointment}
                onText={appendRecognized}
                onFailure={(reason) => Alert.alert('تعذّر تحليل الصورة', imageTextFailureMessage(reason, 'تعذّر قراءة أي نص من هذه الصورة. جرّب صورة أوضح، أو الصق النص يدوياً.'))}
              />
            </Card>

            <PrimaryButton title="تحليل النص وفرز الأدوية" icon="list" tint={colors.success} height={48} onPress={() => analyze()} disabled={!canAnalyze} />

            {hasAnalyzed ? (
              <Card>
                <CardHeader title={`الأدوية المكتشفة (${toArabicDigits(extracted.length)})`} icon="medkit" tint={colors.success} />
                {extracted.length === 0 ? (
                  <T size={13} color={colors.textSecondary}>
                    لم نتعرّف على أدوية معروفة في هذا النص. تأكد أن أسماء الأدوية مكتوبة في أسطر مستقلة، أو أضفها يدوياً.
                  </T>
                ) : (
                  extracted.map((item, index) => (
                    <View key={item.id}>
                      {index > 0 ? <Divider /> : null}
                      <ExtractedMedicationRow item={item} isSelected={selected.has(item.id)} onToggle={() => toggle(item.id)} />
                    </View>
                  ))
                )}
              </Card>
            ) : null}
          </ScrollView>

          <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 8 }}>
            <PrimaryButton
              title={count === 0 ? 'إضافة الأدوية المحددة' : count === 1 ? 'إضافة دواء واحد' : `إضافة ${toArabicDigits(count)} أدوية محددة`}
              icon="checkmark"
              tint={colors.success}
              onPress={addSelected}
              disabled={count === 0}
            />
          </View>
        </View>
      </View>
    </Modal>
  );
}

/** صف دواء مكتشف واحد: شارة اختيار، الاسم ومادته الفعالة، وعدد مرات الاستخدام في اليوم. */
function ExtractedMedicationRow({ item, isSelected, onToggle }: { item: ExtractedMedication; isSelected: boolean; onToggle: () => void }) {
  const colors = useColors();
  const perDay = item.dosesPerDay === 1 ? 'مرة/يوم' : `${toArabicDigits(item.dosesPerDay)} مرات/يوم`;
  return (
    <Pressable
      onPress={onToggle}
      accessibilityRole="checkbox"
      accessibilityState={{ checked: isSelected }}
      accessibilityLabel={`${item.name}، ${perDay}`}
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch, opacity: pressed ? 0.8 : 1 })}
    >
      <Ionicons name={isSelected ? 'checkmark-circle' : 'ellipse-outline'} size={24} color={isSelected ? colors.success : colors.textSecondary} />
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15}>{item.name}</T>
        <T size={12} color={colors.textSecondary} numberOfLines={1}>{item.match.entry.ingredient}</T>
      </View>
      <T size={11} weight="bold" color={colors.warning}>{perDay}</T>
    </Pressable>
  );
}
