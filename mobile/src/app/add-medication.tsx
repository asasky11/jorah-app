import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, KeyboardAvoidingView, Linking, Platform, Pressable, ScrollView, Switch, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { DrugLookupRow, FormRow, InteractionsList, useCatalogVersion } from '@/components/medications/ClinicalProfileCard';
import { DrugCaptureRow } from '@/components/medications/DrugCaptureRow';
import { PillPicker } from '@/components/medications/PillVisual';
import { TimePickerSheet } from '@/components/medications/TimePickerSheet';
import { Card, CardHeader, Chip, Divider, Field, Ionicons, PrimaryButton, T } from '@/components/ui';
import { displayIngredient, drugClassTitles, isConfident, learnFromLookup, lookupDrug, lookupSourceTitles, matches as catalogMatches, normalize, type DrugMatch } from '@/lib/drugCatalog';
import { logAgent } from '@/lib/agentSupervisor';
import { doseText, dosageFormOf, dosageFormSpecs, dosageForms, type DosageForm } from '@/lib/dosageForm';
import {
  defaultTimes,
  dosesOf,
  instructionTitles,
  medicationOccurrences,
  medicationOverviews,
  minutesLabel,
  toArabicDigits,
  type IntakeInstruction,
  type MedicationInfo,
  type PillColor,
  type PillShape,
  type RepeatRule,
} from '@/lib/model';
import { analyze, criticalIssues, type ScheduleAnalysis } from '@/lib/scheduleAdvisor';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

type RepeatKind = RepeatRule['kind'];

/** الأيام من السبت إلى الجمعة بترقيم Swift (الأحد = 1 … السبت = 7). */
const weekdays = [
  { value: 7, title: 'س' },
  { value: 1, title: 'ح' },
  { value: 2, title: 'ن' },
  { value: 3, title: 'ث' },
  { value: 4, title: 'ر' },
  { value: 5, title: 'خ' },
  { value: 6, title: 'ج' },
];

const minutesOf = (iso: string) => {
  const d = new Date(iso);
  return d.getHours() * 60 + d.getMinutes();
};

/** يستنتج قاعدة التكرار من الجرعات المجدولة لدواء موجود (لوضع التعديل). */
function inferRule(times: string[]): { kind: RepeatKind; days: number[] } {
  const days = [...new Set(times.map((t) => new Date(t).toDateString()))];
  if (days.length <= 1) return { kind: 'once', days: [1, 2, 3, 4, 5, 6, 7] };
  const sorted = days.map((d) => new Date(d).getTime()).sort((a, b) => a - b);
  const span = Math.round((sorted[sorted.length - 1] - sorted[0]) / 86400000) + 1;
  if (days.length === span) return { kind: 'daily', days: [1, 2, 3, 4, 5, 6, 7] };
  return { kind: 'weekdays', days: [...new Set(times.map((t) => new Date(t).getDay() + 1))].sort() };
}

/**
 * نافذة إضافة دواء / تعديله (Views/AddReminder/AddMedicationView.swift): الاسم مع التعرف التلقائي،
 * الجرعة وطريقة التناول، شكل الحبة، الأوقات والتكرار، الجدولة الذكية، المخزون، والأهمية.
 */
export default function AddMedication() {
  const colors = useColors();
  const { name: editName, prefill } = useLocalSearchParams<{ name?: string; prefill?: string }>();
  const { snapshot, addMedication, deleteMedication, updateMedication } = useStore();
  const existingInfo = useMemo(() => (editName ? snapshot.medications.find((m) => m.name === editName) ?? null : null), [editName, snapshot.medications]);
  const isEditing = Boolean(existingInfo);

  // وضع التعديل: تعبئة الحقول مرة واحدة من البطاقة والجرعات القادمة.
  const [initial] = useState(() => {
    if (!existingInfo) return null;
    const pending = dosesOf(snapshot.items, existingInfo.name).filter((d) => d.status === 'pending' && new Date(d.time).getTime() > Date.now());
    const source = pending.length ? pending : dosesOf(snapshot.items, existingInfo.name);
    const dailyMinutes = [...new Set(source.map((d) => minutesOf(d.time)))].sort((a, b) => a - b);
    return { info: existingInfo, times: dailyMinutes.length ? dailyMinutes : defaultTimes(1), rule: inferRule(source.map((d) => d.time)) };
  });

  const [name, setName] = useState(initial?.info.name ?? prefill ?? '');
  const [dosage, setDosage] = useState(initial?.info.dosage ?? '');
  const [shape, setShape] = useState<PillShape>(initial?.info.shape ?? 'round');
  const [color, setColor] = useState<PillColor>(initial?.info.color ?? 'white');
  const [instruction, setInstruction] = useState<IntakeInstruction>(initial?.info.instruction ?? 'none');
  const [times, setTimes] = useState<number[]>(initial?.times ?? defaultTimes(1));
  const [repeat, setRepeat] = useState<RepeatKind>(initial?.rule.kind ?? 'daily');
  const [days, setDays] = useState<number[]>(initial?.rule.days ?? [1, 2, 3, 4, 5, 6, 7]);
  const [isCritical, setCritical] = useState(initial?.info.isCritical ?? false);
  const [dosageForm, setDosageForm] = useState<DosageForm>(initial ? dosageFormOf(initial.info) : 'tablet');
  const [doseAmount, setDoseAmount] = useState<number>(initial?.info.doseAmount ?? dosageFormSpecs[initial ? dosageFormOf(initial.info) : 'tablet'].defaultDoseAmount);
  const [packageSize, setPackageSize] = useState(initial?.info.packageSize ?? 30);
  const [remaining, setRemaining] = useState(initial?.info.remainingCount ?? 30);
  const formSpec = dosageFormSpecs[dosageForm];

  /** تغيير الشكل يعيد مقدار الجرعة وسعة العبوة إلى القيم المناسبة له. */
  const selectDosageForm = (form: DosageForm) => {
    if (form === dosageForm) return;
    const spec = dosageFormSpecs[form];
    setDosageForm(form);
    setDoseAmount(spec.defaultDoseAmount);
    setPackageSize(spec.defaultPackageSize);
    setRemaining(spec.defaultPackageSize);
  };
  const [threshold, setThreshold] = useState(initial?.info.lowStockThreshold ?? 5);
  const [editingTime, setEditingTime] = useState<number | null>(null);
  const catalogVersion = useCatalogVersion();

  const trimmedName = name.trim();
  const canSave = trimmedName.length > 0 && times.length > 0 && (repeat !== 'weekdays' || days.length > 0);
  const rule: RepeatRule = repeat === 'weekdays' ? { kind: 'weekdays', weekdays: days } : { kind: repeat };

  const nameMatches = useMemo<DrugMatch[]>(() => {
    void catalogVersion;
    return [...trimmedName].length >= 2 ? catalogMatches(trimmedName, 4) : [];
  }, [trimmedName, catalogVersion]);
  const isRecognized = nameMatches.some(isConfident);

  const analysis = useMemo<ScheduleAnalysis | null>(() => {
    void catalogVersion;
    if ([...trimmedName].length < 2) return null;
    const existing = medicationOverviews(snapshot)
      .filter((o) => o.info.name !== existingInfo?.name)
      .map((o) => ({ name: o.info.name, dailyMinutes: o.dailyMinutes }));
    return analyze({ name: trimmedName, instruction, dosesPerDay: times.length, profile: snapshot.profile, existing });
  }, [trimmedName, instruction, times.length, snapshot, existingInfo?.name, catalogVersion]);

  const scheduledCount = useMemo(
    () => medicationOccurrences({ title: '', detail: '', times, rule, isCritical: false }).length,
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [times, repeat, days]
  );

  /** أي دواء يُجدول وليس في الكتالوج يُبحث عنه في المصادر الرسمية ويُضاف تلقائياً إن وُجد (بلا تأليف). */
  const autoLearn = (name: string) => {
    lookupDrug(name)
      .then((result) => {
        const entry = learnFromLookup(result);
        logAgent('drugLookup', `تعرف تلقائي: ${name}`, 'accepted', `${entry.latinIngredient} · ${lookupSourceTitles[result.source]}${result.isClassVerified ? '' : ' · الفئة غير محددة'}`, result.confidence);
      })
      .catch((error: Error) => {
        logAgent('drugLookup', `تعرف تلقائي: ${name}`, 'failed', error.message);
      });
  };

  const performSave = () => {
    if (!isRecognized) autoLearn(trimmedName);
    if (existingInfo) {
      // تعديل: تُحذف البطاقة وجرعاتها القادمة ثم تُعاد جدولتها، ويُستعاد المخزون بعدها.
      deleteMedication(existingInfo.name);
    }
    addMedication({ name: trimmedName, dosage: dosage.trim(), shape, color, instruction, isCritical, times, rule });
    const stock: MedicationInfo = {
      ...(existingInfo ?? {}),
      name: trimmedName,
      dosage: dosage.trim(),
      shape,
      color,
      instruction,
      isCritical,
      dosageForm,
      doseAmount,
      consumedHalves: 0,
      packageSize: Math.max(1, packageSize),
      remainingCount: Math.min(Math.max(0, remaining), Math.max(1, packageSize)),
      lowStockThreshold: Math.max(0, threshold),
    };
    updateMedication(stock);
    if (router.canGoBack()) router.back();
    else router.replace('/(tabs)/medications');
  };

  /** الحفظ يمر أولاً على فحص السلامة: التعارض الحرج يوقفه ويعرض نافذة التجميد. */
  const save = () => {
    if (analysis && analysis.verdict === 'frozen') {
      const issues = criticalIssues(analysis);
      const message = `لا يمكن جدولة ${trimmedName} تلقائياً:\n${issues.map((i) => `• مع ${i.otherName}: ${i.note}`).join('\n')}\n\nراجع الطبيب أو الصيدلي قبل البدء.`;
      const caregiver = snapshot.caregivers.find((c) => c.status === 'active' && c.phone) ?? snapshot.caregivers.find((c) => c.phone);
      const caregiverPhone = caregiver?.phone ?? snapshot.profile?.caregiverPhone ?? '';
      const caregiverName = caregiver?.name ?? 'شريك الرعاية';
      const notifyCaregiver = () => {
        const digits = caregiverPhone.replace(/\D/g, '');
        if (!digits) return;
        const body = `تنبيه من تطبيق جرعة: تعارض دوائي حرج عند إضافة ${trimmedName}. ${issues.map((i) => `${i.otherName}: ${i.note}`).join(' | ')}. لم تُجدول حتى مراجعة الطبيب.`;
        Linking.openURL(`sms:${digits}${Platform.OS === 'ios' ? '&' : '?'}body=${encodeURIComponent(body)}`).catch(() => undefined);
      };
      if (Platform.OS === 'web') {
        if (window.confirm(`تجميد الجدولة: تعارض حرج\n\n${message}\n\nحفظ بموافقة الطبيب؟`)) performSave();
        return;
      }
      Alert.alert('تجميد الجدولة: تعارض حرج', message, [
        ...(caregiverPhone ? [{ text: `إبلاغ ${caregiverName} الآن`, onPress: notifyCaregiver }] : []),
        { text: 'حفظ بموافقة الطبيب', style: 'destructive', onPress: performSave },
        { text: 'تراجع', style: 'cancel' },
      ]);
      return;
    }
    performSave();
  };

  const showHelp = () => {
    const text =
      'اكتب الاسم التجاري كما يظهر على العبوة بالعربية أو الإنجليزية؛ لا تحتاج معرفة الاسم العلمي، فالتطبيق يتعرف على المادة الفعالة وفئتها بنفسه. ثم اختر عدد المرات في اليوم فتُحدَّد أوقات الجرعات تلقائياً ويمكنك تعديلها.';
    if (Platform.OS === 'web') window.alert(text);
    else Alert.alert('إرشادات سريعة', text, [{ text: 'حسناً' }]);
  };

  const pickMatch = (match: DrugMatch) => {
    const strength = normalize(name).strength;
    setName([match.matchedBrand, strength].filter(Boolean).join(' '));
  };

  const addCustomTime = () => {
    setTimes((current) => {
      const last = current.length ? Math.max(...current) : null;
      return [...current, last === null ? 8 * 60 : (last + 240) % 1440];
    });
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader
        title={isEditing ? 'تعديل الدواء' : 'إضافة دواء'}
        backIcon="close"
        trailing={
          <Pressable onPress={showHelp} accessibilityLabel="إرشادات" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="help-circle-outline" size={24} color={colors.textSecondary} />
          </Pressable>
        }
      />

      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 4, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled">
          <Card>
            <CardHeader title="معلومات الدواء" icon="medical" tint={colors.success} />
            <View style={{ gap: 10 }}>
              <Field icon="text-outline" placeholder="الاسم التجاري كما على العبوة (مثال: بنادول ٥٠٠)" value={name} onChangeText={setName} />
              <DrugCaptureRow
                onRecognized={(drug) => setName(drug.strength && !drug.name.includes(drug.strength) ? `${drug.name} ${drug.strength}` : drug.name)}
                onDictated={setName}
              />
              <DrugRecognitionRow matches={nameMatches} onPick={pickMatch} />
              {!isRecognized && [...trimmedName].length >= 3 ? <DrugLookupRow name={trimmedName} /> : null}
              <Field icon="information-circle-outline" placeholder="الجرعة (مثال: قرص واحد بعد الأكل)" value={dosage} onChangeText={setDosage} />
            </View>
            <Divider />
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, marginBottom: 8 }}>
              <Ionicons name="restaurant-outline" size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
              <T>طريقة التناول</T>
            </View>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {(Object.keys(instructionTitles) as IntakeInstruction[]).map((option) => (
                <Chip key={option} title={instructionTitles[option]} selected={instruction === option} onPress={() => setInstruction(option)} tint={colors.appointment} />
              ))}
            </View>
          </Card>

          <Card>
            <CardHeader title="شكل الدواء" icon="medical" tint={colors.success} />
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {dosageForms.map((form) => (
                <Chip key={form} title={dosageFormSpecs[form].title} icon={dosageFormSpecs[form].icon as never} selected={dosageForm === form} onPress={() => selectDosageForm(form)} tint={colors.success} />
              ))}
            </View>
            {formSpec.doseAmountOptions.length > 1 ? (
              <>
                <Divider />
                <T>مقدار الجرعة الواحدة</T>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginTop: 8 }}>
                  {formSpec.doseAmountOptions.map((option) => (
                    <Chip key={option} title={doseText(dosageForm, option)} selected={doseAmount === option} onPress={() => setDoseAmount(option)} tint={colors.warning} />
                  ))}
                </View>
              </>
            ) : null}
            <T size={12} color={colors.textSecondary} style={{ marginTop: 10 }}>{formSpec.usageGuidance}</T>
          </Card>

          <Card>
            <CardHeader title="شكل الحبة ولونها" icon="color-palette" tint={colors.appointment} />
            <PillPicker shape={shape} color={color} onShape={setShape} onColor={setColor} />
          </Card>

          <Card>
            <CardHeader title="الوقت والتكرار" icon="time" tint={colors.warning} />
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
              <Ionicons name="repeat-outline" size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
              <T style={{ flex: 1 }}>عدد المرات في اليوم</T>
              {![1, 2, 3, 4].includes(times.length) ? (
                <View style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 10, backgroundColor: colors.warning + '24' }}>
                  <T size={11} weight="bold" color={colors.warning}>مخصص ({toArabicDigits(times.length)})</T>
                </View>
              ) : null}
            </View>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              {[1, 2, 3, 4].map((count) => {
                const selected = times.length === count;
                return (
                  <Pressable
                    key={count}
                    onPress={() => setTimes(defaultTimes(count))}
                    accessibilityRole="button"
                    accessibilityLabel={`${count} مرات في اليوم`}
                    accessibilityState={{ selected }}
                    style={{ flex: 1, height: 50, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: selected ? colors.warning : colors.field }}
                  >
                    <T weight="bold" size={16} color={selected ? '#fff' : colors.textPrimary}>{toArabicDigits(count)}</T>
                    <T size={10} color={selected ? '#fff' : colors.textPrimary}>{count === 1 ? 'مرة' : count === 2 ? 'مرتان' : 'مرات'}</T>
                  </Pressable>
                );
              })}
            </View>

            <Divider />

            <View>
              {times.map((minutes, index) => (
                <View key={index} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
                  <Ionicons name="time-outline" size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
                  <T style={{ flex: 1 }}>الجرعة {toArabicDigits(index + 1)}</T>
                  <Pressable
                    onPress={() => setEditingTime(index)}
                    accessibilityLabel={`وقت الجرعة ${index + 1}`}
                    style={{ paddingHorizontal: 12, height: 36, borderRadius: 10, backgroundColor: colors.field, justifyContent: 'center' }}
                  >
                    <T weight="bold" size={15}>{minutesLabel(minutes)}</T>
                  </Pressable>
                  {times.length > 1 ? (
                    <Pressable onPress={() => setTimes((current) => current.filter((_, i) => i !== index))} accessibilityLabel="حذف هذا الوقت" hitSlop={6} style={{ width: 32, height: 32, alignItems: 'center', justifyContent: 'center' }}>
                      <Ionicons name="remove-circle" size={22} color={colors.alert} />
                    </Pressable>
                  ) : null}
                </View>
              ))}
              <Pressable onPress={addCustomTime} disabled={times.length >= 8} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: metrics.minTouch, opacity: times.length >= 8 ? 0.4 : 1 }}>
                <Ionicons name="add-circle" size={18} color={colors.success} />
                <T size={14} weight="semibold" color={colors.success}>إضافة وقت مخصص</T>
              </Pressable>
            </View>

            <Divider />

            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Chip title="مرة واحدة" selected={repeat === 'once'} onPress={() => setRepeat('once')} tint={colors.warning} />
              <Chip title="يومياً" selected={repeat === 'daily'} onPress={() => setRepeat('daily')} tint={colors.warning} />
              <Chip title="أيام محددة" selected={repeat === 'weekdays'} onPress={() => setRepeat('weekdays')} tint={colors.warning} />
            </View>
            {repeat === 'weekdays' ? (
              <View style={{ flexDirection: 'row', justifyContent: 'space-between', marginTop: 12 }}>
                {weekdays.map((day) => {
                  const on = days.includes(day.value);
                  return (
                    <Pressable
                      key={day.value}
                      onPress={() => setDays((current) => (on ? current.filter((d) => d !== day.value) : [...current, day.value]))}
                      accessibilityState={{ selected: on }}
                      style={{ width: 40, height: 40, borderRadius: 20, alignItems: 'center', justifyContent: 'center', backgroundColor: on ? colors.warning : colors.field }}
                    >
                      <T weight="bold" color={on ? '#fff' : colors.textPrimary} center>{day.title}</T>
                    </Pressable>
                  );
                })}
              </View>
            ) : null}
            <T size={12} color={colors.textSecondary} style={{ marginTop: 10 }}>
              سيُجدول {toArabicDigits(scheduledCount)} جرعة خلال الأسبوعين القادمين.
            </T>
          </Card>

          {analysis ? <SmartScheduleCard analysis={analysis} onApplyTimes={() => setTimes(analysis.suggestedTimes.map((s) => s.minutes))} /> : null}

          <Card>
            <CardHeader title="مخزون العلبة" icon="cube" tint={colors.success} />
            <Stepper icon="cube-outline" title={formSpec.packageLabel} value={packageSize} min={1} max={365} onChange={(v) => { setPackageSize(v); setRemaining((r) => Math.min(r, v)); }} />
            <Divider />
            <Stepper icon="list-outline" title="المتبقي الآن" value={remaining} min={0} max={packageSize} onChange={setRemaining} />
            <Divider />
            <Stepper icon="notifications-outline" title="تنبيه عند تبقّي" value={threshold} min={0} max={packageSize} onChange={setThreshold} />
            <T size={12} color={colors.textSecondary} style={{ marginTop: 8 }}>
              {formSpec.tracksQuantity
                ? `يُخصم ${doseText(dosageForm, doseAmount)} من المخزون مع كل جرعة مؤكدة، ويصلك تنبيه عندما يصل إلى الحد المحدد.`
                : 'المرهم يُتابَع بعدد أيام الاستخدام التي حددها الطبيب لا بالكمية.'}
            </T>
          </Card>

          <Card>
            <CardHeader title="الأهمية" icon="alert-circle" tint={colors.alert} />
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
              <Ionicons name="heart-outline" size={20} color={colors.textPrimary} />
              <T style={{ flex: 1 }}>دواء حرج (قلب، أنسولين…)</T>
              <Switch value={isCritical} onValueChange={setCritical} trackColor={{ true: colors.alert }} />
            </View>
            <T size={12} color={colors.textSecondary}>تظهر الأدوية الحرجة بلون التنبيه وتُرسل تنبيهاتها بأعلى أولوية.</T>
          </Card>
        </ScrollView>

        <View style={{ padding: metrics.screenMargin }}>
          <PrimaryButton title={isEditing ? 'حفظ التعديلات' : 'حفظ الدواء'} icon="checkmark" onPress={save} disabled={!canSave} />
        </View>
      </KeyboardAvoidingView>

      <TimePickerSheet
        visible={editingTime !== null}
        title={`وقت الجرعة ${toArabicDigits((editingTime ?? 0) + 1)}`}
        minutes={editingTime !== null ? times[editingTime] ?? 8 * 60 : 8 * 60}
        onClose={() => setEditingTime(null)}
        onConfirm={(value) => {
          setTimes((current) => current.map((m, i) => (i === editingTime ? value : m)));
          setEditingTime(null);
        }}
      />
    </View>
  );
}

/** صف التعرف التلقائي تحت حقل الاسم: شارة «تم التعرف» عند المطابقة المؤكدة، وإلا رقائق «هل تقصد؟». */
function DrugRecognitionRow({ matches, onPick }: { matches: DrugMatch[]; onPick: (match: DrugMatch) => void }) {
  const colors = useColors();
  const confident = matches.find(isConfident);
  if (confident) {
    return (
      <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', paddingVertical: 4 }}>
        <Ionicons name="checkmark-circle" size={20} color={colors.success} style={{ width: 24, textAlign: 'center' }} />
        <View style={{ flex: 1, gap: 1 }}>
          <T size={12} color={colors.textSecondary}>تم التعرف تلقائياً</T>
          <T size={14} weight="semibold">{confident.entry.ingredient} · {drugClassTitles[confident.entry.drugClass]}</T>
        </View>
      </View>
    );
  }
  if (!matches.length) return null;
  return (
    <View style={{ gap: 8, paddingVertical: 4 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name="search-outline" size={14} color={colors.textSecondary} />
        <T size={12} color={colors.textSecondary}>هل تقصد؟</T>
      </View>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8 }}>
        {matches.map((match) => (
          <Pressable
            key={match.entry.latinIngredient}
            onPress={() => onPick(match)}
            accessibilityRole="button"
            accessibilityLabel={`اختيار ${match.matchedBrand}، ${match.entry.ingredient}`}
            style={{ paddingHorizontal: 12, minHeight: metrics.minTouch, borderRadius: 22, backgroundColor: colors.success + '1A', justifyContent: 'center' }}
          >
            <T size={14} weight="semibold">{match.matchedBrand}</T>
            <T size={10} color={colors.textSecondary}>{match.entry.ingredient}</T>
          </Pressable>
        ))}
      </ScrollView>
    </View>
  );
}

/** بطاقة الجدولة الذكية: القرار، المادة الفعالة، الأوقات المقترحة بأسبابها، التعارضات، ونصيحة المريض. */
function SmartScheduleCard({ analysis, onApplyTimes }: { analysis: ScheduleAnalysis; onApplyTimes: () => void }) {
  const colors = useColors();
  const verdict =
    analysis.verdict === 'safe'
      ? { title: 'متابعة آمنة: لا تعارضات معروفة', icon: 'shield-checkmark' as const, tint: colors.success }
      : analysis.verdict === 'adjusted'
        ? { title: 'تعارض خفيف أو متوسط: عُدّلت الأوقات المقترحة آلياً', icon: 'sync' as const, tint: colors.warning }
        : { title: 'تعارض حرج: ستُجمَّد الجدولة حتى مراجعة الطبيب', icon: 'hand-left' as const, tint: colors.alert };
  const entry = analysis.drug.entry;
  return (
    <Card>
      <CardHeader title="الجدولة الذكية" icon="bulb" tint={verdict.tint} />
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, padding: 10, borderRadius: 12, backgroundColor: verdict.tint + '1A' }}>
        <Ionicons name={verdict.icon} size={18} color={verdict.tint} />
        <T size={14} weight="semibold" color={verdict.tint} style={{ flex: 1 }}>{verdict.title}</T>
      </View>
      <Divider />
      {entry ? (
        <FormRow icon="flask-outline" title="المادة الفعالة">
          <T size={14} weight="semibold">{displayIngredient(analysis.drug) ?? entry.ingredient}</T>
          <T size={12} color={colors.textSecondary}>{drugClassTitles[entry.drugClass]}</T>
        </FormRow>
      ) : (
        <View style={{ flexDirection: 'row', gap: 8, alignItems: 'flex-start', minHeight: metrics.minTouch }}>
          <Ionicons name="help-circle-outline" size={18} color={colors.textSecondary} />
          <T size={13} color={colors.textSecondary} style={{ flex: 1 }}>
            لم يُتعرف على الدواء بعد؛ يحاول التطبيق التعرف عليه تلقائياً تحت حقل الاسم. الأوقات مقترحة من طريقة التناول وروتين المريض فقط.
          </T>
        </View>
      )}
      <Divider />
      <View style={{ gap: 6, paddingVertical: 4 }}>
        {analysis.suggestedTimes.map((suggestion, index) => (
          <View key={`${suggestion.minutes}-${index}`} style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
            <T weight="bold" size={14} style={{ width: 80 }}>{minutesLabel(suggestion.minutes)}</T>
            <T size={13} color={colors.textSecondary} style={{ flex: 1 }}>{suggestion.reason}</T>
          </View>
        ))}
      </View>
      <Pressable
        onPress={onApplyTimes}
        disabled={analysis.verdict === 'frozen'}
        accessibilityRole="button"
        style={{ minHeight: metrics.minTouch, borderRadius: 12, backgroundColor: verdict.tint + '1F', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, opacity: analysis.verdict === 'frozen' ? 0.4 : 1 }}
      >
        <Ionicons name="color-wand-outline" size={16} color={verdict.tint} />
        <T size={14} weight="semibold" color={verdict.tint}>تطبيق الأوقات المقترحة</T>
      </Pressable>
      <Divider />
      <InteractionsList interactions={[...analysis.interactions, ...analysis.contextWarnings]} emptyText="لا تعارضات معروفة مع الأدوية الحالية أو حالة المريض." />
      <Divider />
      <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', paddingVertical: 6 }}>
        <Ionicons name="person" size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
        <View style={{ flex: 1, gap: 2 }}>
          <T size={12} color={colors.textSecondary}>ما سيراه المريض</T>
          <T size={14}>{analysis.patientTip}</T>
        </View>
      </View>
    </Card>
  );
}

/** عدّاد بأزرار ± كما في Stepper في iOS. */
function Stepper({ icon, title, value, min, max, onChange }: { icon: React.ComponentProps<typeof Ionicons>['name']; title: string; value: number; min: number; max: number; onChange: (value: number) => void }) {
  const colors = useColors();
  const button = (symbol: 'add' | 'remove', delta: number, label: string) => {
    const disabled = delta < 0 ? value <= min : value >= max;
    return (
      <Pressable
        onPress={() => onChange(Math.min(max, Math.max(min, value + delta)))}
        disabled={disabled}
        accessibilityLabel={label}
        style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center', opacity: disabled ? 0.35 : 1 }}
      >
        <Ionicons name={symbol} size={18} color={colors.textPrimary} />
      </Pressable>
    );
  };
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T style={{ flex: 1 }}>{title}</T>
      <T weight="bold" color={colors.success} style={{ minWidth: 32 }} center>{toArabicDigits(value)}</T>
      {button('remove', -1, `إنقاص ${title}`)}
      {button('add', 1, `زيادة ${title}`)}
    </View>
  );
}
