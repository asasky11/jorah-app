import { useMemo } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, Switch, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { HeroValue, MetricRow, NoReadingText, relativeTime } from '@/components/health/Pieces';
import { VitalEntryForm } from '@/components/health/VitalEntryForm';
import { VitalTrendCard } from '@/components/health/VitalTrendCard';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, SecondaryButton, T, type IconName } from '@/components/ui';
import { recordTypeTitles, requestedRecordTypes, useHealthConnect, type HealthConnectState, type HealthSnapshot } from '@/lib/healthConnect';
import { useStore } from '@/lib/store';
import { buildHealthSummary, useVitals } from '@/lib/vitals';
import { metrics, useColors } from '@/theme';

/**
 * لوحة «صحتي»: على أندرويد تُقرأ بيانات الساعة (Wear OS، سامسونج، وغيرها) من Health Connect،
 * وهو نظير تطبيق «صحتي» في iOS. القياسات اليدوية تكمّل ما لا ترسله الساعة.
 */
export default function HealthDashboard() {
  const colors = useColors();
  const { settings, updateSettings, snapshot } = useStore();
  const vitals = useVitals();
  const health = useHealthConnect();
  const watch = health.availability === 'connected' ? health.snapshot : null;
  const summary = useMemo(
    () => buildHealthSummary(vitals.entries, settings.shareHealthWithCaregivers, watch),
    [vitals.entries, settings.shareHealthWithCaregivers, watch]
  );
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
          <HealthConnectCard health={health} />

          <ShareWithCaregiversCard
            enabled={settings.shareHealthWithCaregivers}
            onChange={(value) => updateSettings({ shareHealthWithCaregivers: value })}
            hasSummary={summary !== null}
            caregiverCount={caregiverCount}
            watchConnected={watch !== null}
          />

          <HeartCard watch={watch} />
          <BloodOxygenCard watch={watch} />
          <ECGCard />
          <VitalsCard watch={watch} latestBP={vitals.latest('bloodPressure')} />
          <SleepCard watch={watch} />
          <StepsCard watch={watch} />
          <MindfulnessCard watch={watch} />

          <VitalEntryForm onSave={(input) => vitals.add(input)} />
          <VitalTrendCard kind="bloodPressure" entries={vitals.byKind('bloodPressure')} onDelete={vitals.remove} />
          <VitalTrendCard kind="glucose" entries={vitals.byKind('glucose')} onDelete={vitals.remove} />
          <VitalTrendCard kind="weight" entries={vitals.byKind('weight')} onDelete={vitals.remove} />

          <T size={12} color={colors.textSecondary} center style={{ paddingHorizontal: 8 }}>
            بيانات Health Connect تُقرأ على هذا الجهاز فقط ولا تُرسل إلى أي خادم إلا إن فعّلت المشاركة مع شركاء الرعاية (ملخص مختصر). القراءات للمتابعة وليست تشخيصاً طبياً.
          </T>
        </ScrollView>
      </KeyboardAvoidingView>
    </View>
  );
}

// MARK: - الربط والمشاركة

/** بطاقة ربط Health Connect: الحالة، زر الربط/التحديث، وما يُقرأ من أنواع البيانات. */
function HealthConnectCard({ health }: { health: HealthConnectState }) {
  const colors = useColors();
  const items: { icon: IconName; title: string }[] = [
    { icon: 'heart', title: 'نبض القلب ونبض الراحة وتغيّره' },
    { icon: 'cloud-outline', title: 'أكسجين الدم ومعدل التنفس' },
    { icon: 'thermometer-outline', title: 'الحرارة وضغط الدم' },
    { icon: 'bed-outline', title: 'النوم ومراحله' },
    { icon: 'walk-outline', title: 'الخطوات والانتباه الذهني' },
    { icon: 'flask-outline', title: 'سكر الدم والوزن من أجهزة القياس المتصلة' },
  ];

  if (health.availability === 'unsupported') {
    return (
      <Card>
        <CardHeader title="ربط الساعة الذكية" icon="watch-outline" tint={colors.alert} />
        <Notice icon="information-circle" tint={colors.warning} text="قراءة بيانات الساعة متاحة على أندرويد عبر Health Connect وعلى iPhone عبر تطبيق «صحتي». على هذه المنصة يمكنك تسجيل القياسات يدوياً أدناه." />
      </Card>
    );
  }

  const connected = health.availability === 'connected';
  const missing = connected ? requestedRecordTypes.filter((t) => !health.granted.includes(t)) : [];

  return (
    <Card>
      <CardHeader
        title="Health Connect"
        icon="watch-outline"
        tint={connected ? colors.success : colors.alert}
        trailing={
          connected ? (
            <Pressable accessibilityRole="button" accessibilityLabel="تحديث البيانات" onPress={() => health.refresh()} disabled={health.isSyncing} style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="refresh" size={20} color={health.isSyncing ? colors.textSecondary : colors.success} />
            </Pressable>
          ) : undefined
        }
      />

      {health.availability === 'notInstalled' && (
        <>
          <Notice icon="download-outline" tint={colors.warning} text="تطبيق Health Connect غير مثبت على هذا الهاتف. ثبّته من Google Play (مدمج في أندرويد 14 وما بعده) ثم عد لربط ساعتك." />
          <PrimaryButton title="تثبيت Health Connect" icon="logo-google-playstore" onPress={health.openSettings} tint={colors.alert} />
        </>
      )}

      {health.availability === 'updateRequired' && (
        <>
          <Notice icon="arrow-up-circle-outline" tint={colors.warning} text="يحتاج Health Connect إلى تحديث من Google Play قبل أن يتمكن جرعة من قراءة بيانات الساعة." />
          <PrimaryButton title="تحديث Health Connect" icon="logo-google-playstore" onPress={health.openSettings} tint={colors.alert} />
        </>
      )}

      {health.availability === 'notConnected' && (
        <>
          <T size={14} color={colors.textSecondary} style={{ marginBottom: 10 }}>
            اربط ساعتك (Wear OS، سامسونج Galaxy Watch، Fitbit، Xiaomi وغيرها) عبر Health Connect ليقرأ جرعة قراءة فقط ما يلي:
          </T>
          {items.map((item) => (
            <View key={item.title} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 36 }}>
              <Ionicons name={item.icon} size={18} color={colors.alert} style={{ width: 24, textAlign: 'center' }} />
              <T size={15}>{item.title}</T>
            </View>
          ))}
          <PrimaryButton title="ربط Health Connect" icon="link-outline" onPress={() => health.connect()} tint={colors.alert} loading={health.isSyncing} style={{ marginTop: 12 }} />
        </>
      )}

      {connected && (
        <>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
            <Ionicons name="checkmark-circle" size={20} color={colors.success} />
            <T size={15} style={{ flex: 1 }}>
              مربوط. {health.isSyncing ? 'جارٍ القراءة…' : health.snapshot ? `آخر قراءة ${relativeTime(health.snapshot.fetchedAt)}` : 'لا بيانات بعد.'}
            </T>
          </View>
          {health.snapshot && isSnapshotEmpty(health.snapshot) && (
            <Notice icon="information-circle" tint={colors.warning} text="لا توجد بيانات في Health Connect بعد. تأكد أن تطبيق ساعتك (Samsung Health، Fitbit، Google Fit…) يكتب بياناته إلى Health Connect من إعداداته." />
          )}
          {missing.length > 0 && (
            <T size={12} color={colors.textSecondary} style={{ paddingTop: 4 }}>
              غير مسموح بقراءة: {missing.map((t) => recordTypeTitles[t]).join('، ')}. يمكنك السماح من إعدادات Health Connect.
            </T>
          )}
          <View style={{ flexDirection: 'row', gap: 8, marginTop: 10 }}>
            <SecondaryButton title="إعدادات Health Connect" icon="settings-outline" onPress={health.openSettings} style={{ flex: 1 }} />
            <SecondaryButton title="فصل" icon="unlink-outline" onPress={() => health.disconnect()} color={colors.alert} />
          </View>
        </>
      )}

      {health.error && (
        <T size={12} color={colors.alert} style={{ paddingTop: 8 }}>
          {health.error}
        </T>
      )}
    </Card>
  );
}

function Notice({ icon, tint, text }: { icon: IconName; tint: string; text: string }) {
  return (
    <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', backgroundColor: tint + '1F', borderRadius: metrics.innerRadius, padding: 12, marginBottom: 12 }}>
      <Ionicons name={icon} size={20} color={tint} />
      <T size={13} style={{ flex: 1 }}>
        {text}
      </T>
    </View>
  );
}

function isSnapshotEmpty(s: HealthSnapshot) {
  return !s.heartRate && !s.restingHeartRate && !s.bloodOxygen && !s.respiratoryRate && !s.bloodPressure && !s.sleep && s.stepsToday === undefined && !s.glucose && !s.weight && !s.bodyTemperature;
}

/** مفتاح مشاركة ملخص المؤشرات مع شركاء الرعاية المرتبطين. */
function ShareWithCaregiversCard({ enabled, onChange, hasSummary, caregiverCount, watchConnected }: { enabled: boolean; onChange: (value: boolean) => void; hasSummary: boolean; caregiverCount: number; watchConnected: boolean }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="المشاركة مع شركاء الرعاية" icon="people" tint={colors.success} />
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, minHeight: metrics.minTouch }}>
        <Ionicons name="watch-outline" size={18} color={colors.success} style={{ width: 24, textAlign: 'center', marginTop: 2 }} />
        <View style={{ flex: 1, gap: 2 }}>
          <T size={15}>إرسال ملخص المؤشرات</T>
          <T size={12} color={colors.textSecondary}>
            {watchConnected ? 'النبض ونبض الراحة والأكسجين والتنفس وساعات النوم من الساعة، وضغط الدم من الأحدث بين الساعة والقياس اليدوي.' : 'ضغط الدم من القياسات اليدوية؛ وعند ربط Health Connect: النبض والأكسجين والتنفس والنوم.'} تتبع الدورة لا يُشارك أبداً.
          </T>
        </View>
        <Switch value={enabled} onValueChange={onChange} trackColor={{ true: colors.success }} accessibilityLabel="إرسال ملخص المؤشرات" />
      </View>
      <T size={13} color={colors.textSecondary} style={{ paddingTop: 6 }}>
        {enabled
          ? hasSummary
            ? `يصل الملخص بعد كل قياس إلى ${caregiverCount > 0 ? `${caregiverCount} من ` : ''}الشركاء الذين ربطوا حسابهم برمزك، ويظهر في شاشة «موقع المريض» لديهم.`
            : 'المشاركة مفعّلة. اربط ساعتك أو سجّل قياساً واحداً على الأقل ليُرسل الملخص إلى شركائك.'
          : 'معطّل. تبقى المؤشرات على هذا الجهاز فقط.'}
      </T>
    </Card>
  );
}

// MARK: - بطاقات بيانات الساعة

type Watch = HealthSnapshot | null;

const fmt = (value: number, digits = 0) => value.toFixed(digits);
const range = (r?: { min: number; max: number }, digits = 0) => (r ? `${fmt(r.min, digits)}–${fmt(r.max, digits)}` : null);

function HeartCard({ watch }: { watch: Watch }) {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="نبض القلب" icon="heart" tint={colors.alert} />
      {watch?.heartRate ? <HeroValue value={fmt(watch.heartRate.value)} unit="نبضة/دقيقة" date={watch.heartRate.date} tint={colors.alert} /> : <NoReadingText />}
      <Divider />
      <MetricRow icon="swap-vertical-outline" title="مدى اليوم" value={range(watch?.heartRateRange)} unit="نبضة/دقيقة" />
      <Divider />
      <MetricRow icon="bed-outline" title="نبض الراحة" value={watch?.restingHeartRate ? fmt(watch.restingHeartRate.value) : null} unit="نبضة/دقيقة" date={watch?.restingHeartRate?.date} />
      <Divider />
      <MetricRow icon="pulse-outline" title="تغيّر النبض (HRV)" value={watch?.hrv ? fmt(watch.hrv.value) : null} unit="م.ث" date={watch?.hrv?.date} />
    </Card>
  );
}

function BloodOxygenCard({ watch }: { watch: Watch }) {
  const colors = useColors();
  const low = watch?.bloodOxygen && watch.bloodOxygen.value < 90;
  return (
    <Card>
      <CardHeader title="أكسجين الدم" icon="cloud-outline" tint={low ? colors.alert : colors.appointment} />
      {watch?.bloodOxygen ? <HeroValue value={fmt(watch.bloodOxygen.value)} unit="٪" date={watch.bloodOxygen.date} tint={low ? colors.alert : colors.appointment} /> : <NoReadingText />}
      {low && (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingTop: 4 }}>
          <Ionicons name="warning" size={15} color={colors.alert} />
          <T size={12} color={colors.alert}>
            قراءة منخفضة؛ إن تكررت مع ضيق نفس راجع الطبيب.
          </T>
        </View>
      )}
      <Divider />
      <MetricRow icon="swap-vertical-outline" title="مدى اليوم" value={range(watch?.bloodOxygenRange)} unit="٪" />
    </Card>
  );
}

function ECGCard() {
  const colors = useColors();
  return (
    <Card>
      <CardHeader title="تخطيط القلب" icon="pulse" tint={colors.appointment} />
      <NoReadingText message="تخطيط القلب لا يُتاح عبر Health Connect حالياً؛ راجعه في تطبيق ساعتك (Samsung Health مثلاً)." />
    </Card>
  );
}

function VitalsCard({ watch, latestBP }: { watch: Watch; latestBP?: { value: number; secondary?: number; date: string } }) {
  const colors = useColors();
  // ضغط الدم: الأحدث بين الساعة/جهاز القياس والإدخال اليدوي.
  const watchBP = watch?.bloodPressure;
  const bp = latestBP && (!watchBP || latestBP.date > watchBP.date) ? { systolic: latestBP.value, diastolic: latestBP.secondary ?? 0, date: latestBP.date } : watchBP ?? null;
  return (
    <Card>
      <CardHeader title="العلامات الحيوية" icon="medkit-outline" tint={colors.success} />
      <MetricRow icon="leaf-outline" title="معدل التنفس" value={watch?.respiratoryRate ? fmt(watch.respiratoryRate.value, 1) : null} unit="نفس/دقيقة" date={watch?.respiratoryRate?.date} />
      <Divider />
      <MetricRow icon="thermometer-outline" title="درجة الحرارة" value={watch?.bodyTemperature ? fmt(watch.bodyTemperature.value, 1) : null} unit="°م" date={watch?.bodyTemperature?.date} />
      <Divider />
      <MetricRow icon="water" title="ضغط الدم" value={bp ? `${Math.round(bp.systolic)}/${Math.round(bp.diastolic)}` : null} unit="ملم زئبق" date={bp?.date} />
      <Divider />
      <MetricRow icon="flask-outline" title="سكر الدم (جهاز متصل)" value={watch?.glucose ? fmt(watch.glucose.value) : null} unit="ملغ/دل" date={watch?.glucose?.date} />
      <Divider />
      <MetricRow icon="speedometer-outline" title="الوزن (ميزان متصل)" value={watch?.weight ? fmt(watch.weight.value, 1) : null} unit="كغ" date={watch?.weight?.date} />
    </Card>
  );
}

function SleepCard({ watch }: { watch: Watch }) {
  const colors = useColors();
  const sleep = watch?.sleep;
  const stages: { key: 'deep' | 'light' | 'rem' | 'awake'; title: string; color: string }[] = [
    { key: 'deep', title: 'عميق', color: '#3B4F9E' },
    { key: 'light', title: 'أساسي', color: '#3B6E9E' },
    { key: 'rem', title: 'حركة العين السريعة (REM)', color: '#6FA8DC' },
    { key: 'awake', title: 'استيقاظ', color: '#D99B26' },
  ];
  const minutes = (m?: number) => (m === undefined ? null : m >= 60 ? `${Math.floor(m / 60)} س ${Math.round(m % 60)} د` : `${Math.round(m)} د`);
  return (
    <Card>
      <CardHeader title="النوم" icon="bed" tint={colors.appointment} />
      {sleep ? (
        <>
          <HeroValue value={sleep.asleepHours.toFixed(1)} unit="ساعة نوم" date={sleep.end} tint={colors.appointment} />
          <T size={12} color={colors.textSecondary}>
            {new Date(sleep.start).toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })} ← {new Date(sleep.end).toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })}
            {sleep.asleepHours < 6 ? ' · أقل من ٦ ساعات؛ قلة النوم ترفع الضغط والسكر.' : ''}
          </T>
        </>
      ) : (
        <NoReadingText message="لا توجد بيانات نوم. مراحل النوم تظهر عند ارتداء ساعة تتبع النوم أثناء الليل." />
      )}
      <Divider />
      {stages.map((stage, index) => (
        <View key={stage.title}>
          <MetricRow icon="ellipse" title={stage.title} iconTint={stage.color} value={minutes(sleep?.stages[stage.key])} />
          {index < stages.length - 1 && <Divider />}
        </View>
      ))}
    </Card>
  );
}

function StepsCard({ watch }: { watch: Watch }) {
  const colors = useColors();
  const steps = watch?.stepsToday;
  return (
    <Card>
      <CardHeader title="الخطوات والنشاط" icon="walk" tint={colors.success} />
      <HeroValue value={steps === undefined ? '—' : steps.toLocaleString('ar')} unit="خطوة اليوم" tint={colors.success} />
      <NoReadingText message={steps === undefined ? 'تُقرأ الخطوات من Health Connect عند الربط. امشِ ٣٠ دقيقة يومياً للحفاظ على ضغط وسكر مستقرين.' : steps >= 7000 ? 'ممتاز! حافظ على هذا النشاط.' : 'امشِ ٣٠ دقيقة يومياً للحفاظ على ضغط وسكر مستقرين.'} />
    </Card>
  );
}

function MindfulnessCard({ watch }: { watch: Watch }) {
  const colors = useColors();
  const sessions = watch?.mindfulnessSessionsToday ?? 0;
  const minutes = watch?.mindfulnessMinutesToday ?? 0;
  return (
    <Card>
      <CardHeader title="الانتباه الذهني" icon="leaf" tint={colors.warning} />
      {sessions > 0 ? (
        <HeroValue value={String(Math.round(minutes))} unit={`دقيقة في ${sessions} ${sessions === 1 ? 'جلسة' : 'جلسات'} اليوم`} tint={colors.warning} />
      ) : (
        <NoReadingText message="لا جلسات اليوم. دقيقة تنفّس هادئ قبل الدواء تهدّئ القلق." />
      )}
    </Card>
  );
}
