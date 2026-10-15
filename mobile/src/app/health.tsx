import { useMemo } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, Switch, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { HeroValue, MetricRow, NoReadingText } from '@/components/health/Pieces';
import { VitalEntryForm } from '@/components/health/VitalEntryForm';
import { VitalTrendCard } from '@/components/health/VitalTrendCard';
import { Card, CardHeader, Divider, Ionicons, T, type IconName } from '@/components/ui';
import { useStore } from '@/lib/store';
import { buildHealthSummary, useVitals } from '@/lib/vitals';
import { metrics, useColors } from '@/theme';

/**
 * لوحة «صحتي»: على iOS تُقرأ بيانات Apple Watch من تطبيق صحتي؛ على أندرويد لا يوجد مصدر بعد
 * (Health Connect قادم)، فتُعرض البطاقات نفسها فارغة مع تسجيل يدوي لأهم القياسات.
 */
export default function HealthDashboard() {
  const colors = useColors();
  const { settings, updateSettings, snapshot } = useStore();
  const vitals = useVitals();
  const summary = useMemo(() => buildHealthSummary(vitals.entries, settings.shareHealthWithCaregivers), [vitals.entries, settings.shareHealthWithCaregivers]);
  const caregiverCount = snapshot.caregivers.filter((c) => c.status === 'active').length;

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="صحتي والساعة الذكية" />
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView
          contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }}
          showsVerticalScrollIndicator={false}
          keyboardShouldPersistTaps="handled"
        >
          <PlatformNoticeCard />

          <ShareWithCaregiversCard
            enabled={settings.shareHealthWithCaregivers}
            onChange={(value) => updateSettings({ shareHealthWithCaregivers: value })}
            hasSummary={summary !== null}
            caregiverCount={caregiverCount}
          />

          <VitalEntryForm onSave={(input) => vitals.add(input)} />
          <VitalTrendCard kind="bloodPressure" entries={vitals.byKind('bloodPressure')} onDelete={vitals.remove} />
          <VitalTrendCard kind="glucose" entries={vitals.byKind('glucose')} onDelete={vitals.remove} />
          <VitalTrendCard kind="weight" entries={vitals.byKind('weight')} onDelete={vitals.remove} />

          {/* بطاقات بيانات الساعة كما في iOS، فارغة حتى يُدعم Health Connect */}
          <HeartCard />
          <BloodOxygenCard />
          <ECGCard />
          <VitalsCard latestBP={vitals.latest('bloodPressure')} />
          <SleepCard />
          <StepsCard />
          <MindfulnessCard />

          <T size={12} color={colors.textSecondary} center style={{ paddingHorizontal: 8 }}>
            القياسات اليدوية تُحفظ على هذا الجهاز فقط ولا تُرسل إلى أي خادم إلا إن فعّلت المشاركة مع شركاء الرعاية. القراءات للمتابعة وليست تشخيصاً طبياً.
          </T>
        </ScrollView>
      </KeyboardAvoidingView>
    </View>
  );
}

// MARK: - الربط والمشاركة

/** إشعار واضح: بيانات Apple Watch/صحتي خاصة بـ iOS، ودعم Health Connect قادم. */
function PlatformNoticeCard() {
  const colors = useColors();
  const items: { icon: IconName; title: string }[] = [
    { icon: 'heart', title: 'نبض القلب ونبض الراحة وتغيّره' },
    { icon: 'cloud-outline', title: 'أكسجين الدم ومعدل التنفس' },
    { icon: 'pulse', title: 'تخطيط القلب' },
    { icon: 'thermometer-outline', title: 'الحرارة وضغط الدم' },
    { icon: 'bed-outline', title: 'النوم ومراحله' },
    { icon: 'walk-outline', title: 'الخطوات والنشاط' },
  ];
  return (
    <Card>
      <CardHeader title="ربط الساعة الذكية" icon="watch-outline" tint={colors.alert} />
      <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', backgroundColor: colors.warning + '1F', borderRadius: metrics.innerRadius, padding: 12, marginBottom: 12 }}>
        <Ionicons name="information-circle" size={20} color={colors.warning} />
        <T size={13} style={{ flex: 1 }}>
          قراءة بيانات Apple Watch من تطبيق «صحتي» متاحة في نسخة iPhone فقط. دعم Health Connect على أندرويد (ساعات Wear OS وسامسونج وغيرها) قادم في تحديث لاحق. حتى ذلك الوقت يمكنك تسجيل أهم القياسات يدوياً أدناه.
        </T>
      </View>
      <T size={14} color={colors.textSecondary} style={{ marginBottom: 6 }}>
        ما الذي سيُقرأ عند توفر الدعم:
      </T>
      {items.map((item) => (
        <View key={item.title} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 36 }}>
          <Ionicons name={item.icon} size={18} color={colors.alert} style={{ width: 24, textAlign: 'center' }} />
          <T size={15}>{item.title}</T>
        </View>
      ))}
    </Card>
  );
}

/** مفتاح مشاركة ملخص المؤشرات مع شركاء الرعاية المرتبطين. */
function ShareWithCaregiversCard({ enabled, onChange, hasSummary, caregiverCount }: { enabled: boolean; onChange: (value: boolean) => void; hasSummary: boolean; caregiverCount: number }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="المشاركة مع شركاء الرعاية" icon="people" tint={colors.success} />
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, minHeight: metrics.minTouch }}>
        <Ionicons name="watch-outline" size={18} color={colors.success} style={{ width: 24, textAlign: 'center', marginTop: 2 }} />
        <View style={{ flex: 1, gap: 2 }}>
          <T size={15}>إرسال ملخص المؤشرات</T>
          <T size={12} color={colors.textSecondary}>
            ضغط الدم وسكر الدم والوزن من القياسات اليدوية فقط؛ وعند دعم الساعة: النبض والأكسجين والتنفس والنوم ونتيجة تخطيط القلب. تتبع الدورة لا يُشارك أبداً.
          </T>
        </View>
        <Switch value={enabled} onValueChange={onChange} trackColor={{ true: colors.success }} accessibilityLabel="إرسال ملخص المؤشرات" />
      </View>
      <T size={13} color={colors.textSecondary} style={{ paddingTop: 6 }}>
        {enabled
          ? hasSummary
            ? `يصل الملخص بعد كل قياس إلى ${caregiverCount > 0 ? `${caregiverCount} من ` : ''}الشركاء الذين ربطوا حسابهم برمزك، ويظهر في شاشة «موقع المريض» لديهم.`
            : 'المشاركة مفعّلة. سجّل قياساً واحداً على الأقل ليُرسل الملخص إلى شركائك.'
          : 'معطّل. تبقى المؤشرات على هذا الجهاز فقط.'}
      </T>
    </Card>
  );
}

// MARK: - بطاقات بيانات الساعة (فارغة على أندرويد حالياً)

function HeartCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="نبض القلب" icon="heart" tint={colors.alert} />
      <NoReadingText />
      <Divider />
      <MetricRow icon="swap-vertical-outline" title="مدى اليوم" unit="نبضة/دقيقة" />
      <Divider />
      <MetricRow icon="bed-outline" title="نبض الراحة" unit="نبضة/دقيقة" />
      <Divider />
      <MetricRow icon="pulse-outline" title="تغيّر النبض (HRV)" unit="م.ث" />
    </Card>
  );
}

function BloodOxygenCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="أكسجين الدم" icon="cloud-outline" tint={colors.appointment} />
      <NoReadingText />
      <Divider />
      <MetricRow icon="swap-vertical-outline" title="مدى اليوم" unit="٪" />
    </Card>
  );
}

function ECGCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="تخطيط القلب" icon="pulse" tint={colors.appointment} />
      <NoReadingText message="لا يوجد تخطيط قلب بعد. سيظهر هنا التصنيف ومتوسط النبض عند ربط ساعة تدعم التخطيط." />
    </Card>
  );
}

function VitalsCard({ latestBP }: { latestBP?: { value: number; secondary?: number; date: string } }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="العلامات الحيوية" icon="medkit-outline" tint={colors.success} />
      <MetricRow icon="leaf-outline" title="معدل التنفس" unit="نفس/دقيقة" />
      <Divider />
      <MetricRow icon="thermometer-outline" title="درجة الحرارة" unit="°م" />
      <Divider />
      <MetricRow icon="watch-outline" title="حرارة المعصم أثناء النوم" unit="°م" />
      <Divider />
      <MetricRow
        icon="water"
        title="ضغط الدم"
        value={latestBP ? `${Math.round(latestBP.value)}/${Math.round(latestBP.secondary ?? 0)}` : null}
        unit="ملم زئبق"
        date={latestBP?.date}
      />
    </Card>
  );
}

function SleepCard() {
  const colors = useColors();
  const stages: { title: string; color: string }[] = [
    { title: 'عميق', color: '#3B4F9E' },
    { title: 'أساسي', color: '#3B6E9E' },
    { title: 'حركة العين السريعة (REM)', color: '#6FA8DC' },
    { title: 'استيقاظ', color: '#D99B26' },
  ];
  return (
    <Card>
      <CardHeader title="النوم" icon="bed" tint={colors.appointment} />
      <NoReadingText message="لا توجد بيانات نوم. مراحل النوم تظهر عند ربط ساعة تتبع النوم عبر Health Connect." />
      <Divider />
      {stages.map((stage, index) => (
        <View key={stage.title}>
          <MetricRow icon="ellipse" title={stage.title} iconTint={stage.color} />
          {index < stages.length - 1 && <Divider />}
        </View>
      ))}
    </Card>
  );
}

function StepsCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="الخطوات والنشاط" icon="walk" tint={colors.success} />
      <HeroValue value="—" unit="خطوة اليوم" tint={colors.success} />
      <NoReadingText message="تُقرأ الخطوات من Health Connect عند توفر الدعم. امشِ ٣٠ دقيقة يومياً للحفاظ على ضغط وسكر مستقرين." />
    </Card>
  );
}

function MindfulnessCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="الانتباه الذهني" icon="leaf" tint={colors.warning} />
      <NoReadingText message="لا جلسات اليوم. دقيقة تنفّس هادئ قبل الدواء تهدّئ القلق." />
    </Card>
  );
}
