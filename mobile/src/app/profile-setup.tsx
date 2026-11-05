import * as ImagePicker from 'expo-image-picker';
import { router, useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { Pressable, ScrollView, Switch, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  conditionIcons,
  DailyRoutineCard,
  DatePickerModal,
  FormRow,
  HealthClusterCard,
  HospitalRecordsCard,
  MultilineField,
  ProfileAvatar,
} from '@/components/profile/ProfileForms';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import {
  ageGroupForAge,
  ageGroupTitles,
  ageYears,
  bloodTypes,
  conditionTitles,
  standardRoutine,
  toArabicDigits,
  type AgeGroup,
  type ChronicCondition,
  type MedicalProfile,
} from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

type Step = 'identity' | 'health' | 'care';
const steps: Step[] = ['identity', 'health', 'care'];
const stepMeta: Record<Step, { title: string; subtitle: string; icon: IconName }> = {
  identity: { title: 'من أنت؟', subtitle: 'اسمك وصورتك وفئتك العمرية لتخصيص التجربة', icon: 'id-card' },
  health: { title: 'حالتك الصحية', subtitle: 'اختر الأمراض المزمنة ليتكيّف التطبيق مع احتياجك', icon: 'heart' },
  care: { title: 'نمط الرعاية', subtitle: 'فعّل وضع الرعاية الميسّر إن كان المريض من كبار السن', icon: 'hand-left' },
};

/** معالج إعداد الملف الطبي بثلاث خطوات (ProfileSetupView في iOS)؛ وضع التعديل عبر ?edit=1. */
export default function ProfileSetup() {
  const colors = useColors();
  const { edit } = useLocalSearchParams<{ edit?: string }>();
  const { account, snapshot, saveProfile } = useStore();
  const isEditing = edit === '1';
  const initialName = account?.isGuest ? '' : (account?.displayName ?? '');
  const existing = isEditing ? snapshot.profile : null;

  const [draft, setDraft] = useState<MedicalProfile>(() => ({
    name: initialName,
    ageGroup: 'from40To59',
    conditions: [],
    healthNotes: '',
    allergies: '',
    isAlzheimerModeEnabled: false,
    caregiverPhone: '',
    prefersLightInterface: false,
    routine: standardRoutine,
    hospitalRecords: [],
    ...(existing ?? {}),
  }));
  const [step, setStep] = useState<Step>('identity');
  const stepIndex = steps.indexOf(step);
  const canContinue = step !== 'identity' || draft.name.trim().length > 0;
  const update = (change: Partial<MedicalProfile>) => setDraft((current) => ({ ...current, ...change }));

  const finish = () => {
    const profile: MedicalProfile = { ...draft, name: draft.name.trim() || initialName || 'مستخدم جرعة' };
    // وضع الزهايمر يستخدم الواجهة الفاتحة دائماً وفق المواصفات.
    if (profile.isAlzheimerModeEnabled) profile.prefersLightInterface = true;
    saveProfile(profile);
    if (isEditing) router.back();
  };

  const goNext = () => (stepIndex < steps.length - 1 ? setStep(steps[stepIndex + 1]) : finish());
  const goBack = () => stepIndex > 0 && setStep(steps[stepIndex - 1]);
  const meta = stepMeta[step];

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={isEditing ? ['bottom'] : ['top', 'bottom']}>
      {isEditing ? (
        <ScreenHeader title="تعديل الملف الطبي" />
      ) : (
        <View style={{ height: metrics.minTouch, flexDirection: 'row', justifyContent: 'flex-end', alignItems: 'center', paddingHorizontal: metrics.screenMargin }}>
          <Pressable accessibilityRole="button" onPress={finish} style={{ flexDirection: 'row', alignItems: 'center', gap: 4, minHeight: metrics.minTouch }}>
            <T size={14} weight="semibold" color={colors.textSecondary}>
              تخطي الآن
            </T>
            <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
          </Pressable>
        </View>
      )}

      <View style={{ paddingHorizontal: metrics.screenMargin, paddingBottom: 16, gap: 20 }}>
        <View style={{ alignItems: 'center', gap: 10 }}>
          <View style={{ width: 48, height: 48, borderRadius: 24, backgroundColor: colors.tint + '24', alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name={meta.icon} size={22} color={colors.tint} />
          </View>
          <T weight="bold" size={24}>
            {meta.title}
          </T>
          <T size={14} color={colors.textSecondary} center>
            {meta.subtitle}
          </T>
        </View>
        <View style={{ flexDirection: 'row', gap: 6 }} accessibilityLabel={`الخطوة ${toArabicDigits(stepIndex + 1)} من ${toArabicDigits(steps.length)}`}>
          {steps.map((item, index) => (
            <View key={item} style={{ flex: 1, height: 6, borderRadius: 3, backgroundColor: index <= stepIndex ? colors.success : colors.textSecondary + '40' }} />
          ))}
        </View>
      </View>

      <ScrollView contentContainerStyle={{ paddingHorizontal: metrics.screenMargin, paddingBottom: 24, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled" showsVerticalScrollIndicator={false}>
        {step === 'identity' && <IdentityStep draft={draft} update={update} />}
        {step === 'health' && <HealthStep draft={draft} update={update} />}
        {step === 'care' && <CareStep draft={draft} update={update} />}
      </ScrollView>

      <View style={{ flexDirection: 'row', gap: 12, paddingHorizontal: metrics.screenMargin, paddingVertical: 12 }}>
        {stepIndex > 0 && (
          <Pressable
            accessibilityRole="button"
            onPress={goBack}
            style={({ pressed }) => ({ width: 120, height: 54, borderRadius: 16, borderWidth: 1, borderColor: colors.separator, backgroundColor: pressed ? colors.field : 'transparent', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 })}
          >
            <Ionicons name="chevron-forward" size={18} color={colors.textPrimary} />
            <T weight="bold" size={16}>
              السابق
            </T>
          </Pressable>
        )}
        <PrimaryButton
          title={stepIndex === steps.length - 1 ? (isEditing ? 'حفظ' : 'حفظ وابدأ') : 'التالي'}
          icon={stepIndex === steps.length - 1 ? 'checkmark' : 'chevron-back'}
          height={54}
          disabled={!canContinue}
          style={{ flex: 1, borderRadius: 16 }}
          onPress={goNext}
        />
      </View>
    </SafeAreaView>
  );
}

type StepProps = { draft: MedicalProfile; update: (change: Partial<MedicalProfile>) => void };

// MARK: - الخطوة الأولى: الهوية

function IdentityStep({ draft, update }: StepProps) {
  const colors = useColors();
  const [pickingDate, setPickingDate] = useState(false);
  const age = ageYears(draft);

  const setBirthDate = (date: Date) => {
    const iso = date.toISOString().replace(/\.\d{3}Z$/, 'Z');
    const years = ageYears({ ...draft, birthDate: iso });
    update({ birthDate: iso, ageGroup: years === null ? draft.ageGroup : ageGroupForAge(years) });
  };

  const pickPhoto = async () => {
    const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!permission.granted) return;
    const result = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'], allowsEditing: true, aspect: [1, 1], quality: 0.3, base64: true });
    if (result.canceled) return;
    const asset = result.assets[0];
    if (asset?.base64) update({ photoData: asset.base64 });
  };

  const sixtyYearsAgo = new Date();
  sixtyYearsAgo.setFullYear(sixtyYearsAgo.getFullYear() - 60);

  return (
    <>
      <Pressable accessibilityRole="button" accessibilityLabel={draft.photoData ? 'تغيير صورة الملف الشخصي' : 'إضافة صورة الملف الشخصي'} onPress={pickPhoto} style={{ alignSelf: 'center' }}>
        <ProfileAvatar photoData={draft.photoData} size={96} />
        <View style={{ position: 'absolute', bottom: 0, end: 0, width: 30, height: 30, borderRadius: 15, backgroundColor: colors.primary, borderWidth: 3, borderColor: colors.background, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="camera" size={14} color="#fff" />
        </View>
      </Pressable>

      <Card>
        <CardHeader title="البيانات الأساسية" icon="person" tint={colors.tint} />
        <Field icon="text-outline" placeholder="الاسم الكامل" value={draft.name} onChangeText={(name) => update({ name })} />
        <Divider />
        {draft.birthDate ? (
          <>
            <FormRow icon="calendar-outline" title="تاريخ الميلاد" onPress={() => setPickingDate(true)}>
              <View style={{ paddingHorizontal: 12, height: 34, borderRadius: 10, backgroundColor: colors.field, justifyContent: 'center' }}>
                <T weight="semibold" size={14}>
                  {new Date(draft.birthDate).toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })}
                </T>
              </View>
              <Pressable accessibilityLabel="مسح تاريخ الميلاد" onPress={() => update({ birthDate: null })} style={{ width: 36, height: 36, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="close-circle" size={20} color={colors.textSecondary} />
              </Pressable>
            </FormRow>
            {age !== null && (
              <T size={12} color={colors.textSecondary}>
                العمر {toArabicDigits(age)} سنة • الفئة: {ageGroupTitles[draft.ageGroup]}
              </T>
            )}
          </>
        ) : (
          <>
            <Pressable accessibilityRole="button" onPress={() => setBirthDate(sixtyYearsAgo)} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
              <Ionicons name="calendar" size={18} color={colors.tint} />
              <T size={14} weight="semibold" color={colors.tint}>
                إضافة تاريخ الميلاد (يظهر على بطاقة التعريف)
              </T>
            </Pressable>
            <Divider />
            <FormRow icon="gift-outline" title="الفئة العمرية" />
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginTop: 6 }}>
              {(Object.keys(ageGroupTitles) as AgeGroup[]).map((group) => (
                <Chip key={group} title={ageGroupTitles[group]} selected={draft.ageGroup === group} onPress={() => update({ ageGroup: group })} />
              ))}
            </View>
          </>
        )}
        <Divider />
        <FormRow icon="water" title="فصيلة الدم" />
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginTop: 6 }}>
          <Chip title="غير محددة" selected={!draft.bloodType} onPress={() => update({ bloodType: null })} tint={colors.alert} />
          {bloodTypes.map((type) => (
            <Chip key={type} title={type} selected={draft.bloodType === type} onPress={() => update({ bloodType: type })} tint={colors.alert} />
          ))}
        </View>
      </Card>

      <HospitalRecordsCard records={draft.hospitalRecords ?? []} onChange={(hospitalRecords) => update({ hospitalRecords })} />

      <DatePickerModal visible={pickingDate} title="تاريخ الميلاد" date={draft.birthDate ? new Date(draft.birthDate) : sixtyYearsAgo} onDismiss={() => setPickingDate(false)} onSave={(date) => { setBirthDate(date); setPickingDate(false); }} />
    </>
  );
}

// MARK: - الخطوة الثانية: الحالة الصحية

function HealthStep({ draft, update }: StepProps) {
  const colors = useColors();
  const toggle = (condition: ChronicCondition) =>
    update({ conditions: draft.conditions.includes(condition) ? draft.conditions.filter((c) => c !== condition) : [...draft.conditions, condition] });
  const highlightsAlzheimer = Boolean(draft.isAlzheimerModeEnabled) || draft.conditions.includes('alzheimer') || draft.ageGroup === 'over60';
  return (
    <>
      <Card>
        <CardHeader title="الأمراض المزمنة" icon="heart" tint={colors.alert} />
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10, paddingTop: 4 }}>
          {(Object.keys(conditionTitles) as ChronicCondition[]).map((condition) => (
            <Chip key={condition} title={conditionTitles[condition]} icon={conditionIcons[condition]} selected={draft.conditions.includes(condition)} onPress={() => toggle(condition)} tint={colors.alert} />
          ))}
        </View>
        <T size={13} color={colors.textSecondary} style={{ marginTop: 10 }}>
          يمكنك اختيار أكثر من حالة أو تركها فارغة.
        </T>
      </Card>

      <Card>
        <CardHeader title="الحساسية" icon="alert-circle" tint={colors.alert} />
        <MultilineField icon="reorder-three-outline" placeholder="حساسية أدوية أو أطعمة، مثل البنسلين (اختياري)" value={draft.allergies ?? ''} onChangeText={(allergies) => update({ allergies })} />
      </Card>

      <Card>
        <CardHeader title="ملاحظات صحية" icon="document-text" tint={colors.warning} />
        <MultilineField icon="reorder-three-outline" placeholder="عمليات سابقة، أمراض أخرى… (اختياري)" value={draft.healthNotes ?? ''} onChangeText={(healthNotes) => update({ healthNotes })} />
      </Card>

      <DailyRoutineCard routine={draft.routine ?? standardRoutine} onChange={(routine) => update({ routine })} />
      <HealthClusterCard selectedID={draft.healthClusterID} highlightsAlzheimer={highlightsAlzheimer} onSelect={(healthClusterID) => update({ healthClusterID })} />
    </>
  );
}

// MARK: - الخطوة الثالثة: نمط الرعاية

function CareStep({ draft, update }: StepProps) {
  const colors = useColors();
  const enabled = Boolean(draft.isAlzheimerModeEnabled);
  return (
    <>
      <Card style={{ gap: 14, borderColor: enabled ? colors.success + '99' : colors.cardBorder, borderWidth: enabled ? 1.5 : 1 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ width: 48, height: 48, borderRadius: 24, backgroundColor: enabled ? colors.success : colors.primary, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="extension-puzzle" size={24} color="#fff" />
          </View>
          <View style={{ flex: 1, gap: 3 }}>
            <T weight="bold" size={16}>
              وضع رعاية الزهايمر الميسّر
            </T>
            <T size={13} color={colors.textSecondary}>
              واجهة بثلاثة عناصر كبيرة فقط وربط بمقدم رعاية
            </T>
          </View>
          <Switch value={enabled} onValueChange={(isAlzheimerModeEnabled) => update({ isAlzheimerModeEnabled })} trackColor={{ true: colors.success, false: colors.separator }} thumbColor="#fff" accessibilityLabel="وضع رعاية الزهايمر" />
        </View>
        <View style={{ gap: 8 }}>
          <FeatureLine icon="medkit" text="الجرعة الحالية بصورة الحبة ولونها بحجم كبير" />
          <FeatureLine icon="call" text="زر اتصال سريع بالقريب" />
          <FeatureLine icon="home" text="زر «طريقي إلى البيت» وتنبيه القريب عند الخروج من النطاق الآمن" />
        </View>
      </Card>

      {enabled && (
        <Card>
          <CardHeader title="مقدم الرعاية" icon="people" tint={colors.tint} />
          <Field icon="call-outline" placeholder="رقم جوال القريب للاتصال السريع" value={draft.caregiverPhone ?? ''} onChangeText={(caregiverPhone) => update({ caregiverPhone })} keyboardType="phone-pad" textContentType="telephoneNumber" />
          <T size={13} color={colors.textSecondary} style={{ marginTop: 8 }}>
            يظهر زر الاتصال بهذا الرقم بحجم كبير في شاشة المريض.
          </T>
        </Card>
      )}

      <Card>
        <CardHeader title="نمط الواجهة" icon="contrast" tint={colors.warning} />
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch, opacity: enabled ? 0.5 : 1 }}>
          <Ionicons name="sunny" size={20} color={colors.warning} />
          <T size={15} style={{ flex: 1 }}>
            واجهة فاتحة دافئة لكبار السن
          </T>
          <Switch value={enabled || Boolean(draft.prefersLightInterface)} disabled={enabled} onValueChange={(prefersLightInterface) => update({ prefersLightInterface })} trackColor={{ true: colors.warning, false: colors.separator }} thumbColor="#fff" />
        </View>
        <T size={13} color={colors.textSecondary}>
          {enabled ? 'وضع الزهايمر يستخدم الواجهة الفاتحة تلقائياً.' : 'الوضع الافتراضي داكن هادئ، ويمكنك التبديل لاحقاً من الإعدادات.'}
        </T>
      </Card>
    </>
  );
}

function FeatureLine({ icon, text }: { icon: IconName; text: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8 }}>
      <Ionicons name={icon} size={14} color={colors.success} style={{ width: 20, marginTop: 3 }} />
      <T size={13} style={{ flex: 1 }}>
        {text}
      </T>
    </View>
  );
}
