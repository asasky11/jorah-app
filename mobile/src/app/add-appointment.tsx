import * as Clipboard from 'expo-clipboard';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useMemo, useRef, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';

import { openLocationInMaps } from '@/components/appointments/AppointmentRow';
import { DateTimeRows, FormRow } from '@/components/appointments/DateTimeRows';
import { leadTimeOptions, leadTimeSeconds, leadTimeTitles, matchingLeadTime, type ReminderLeadTime } from '@/components/appointments/leadTime';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { parseAppointmentText } from '@/lib/appointmentText';
import { isVoiceRecognitionAvailable, startDictation } from '@/lib/drugRecognition';
import { hospitalRecordSummary, isoDate, type ReminderItem } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** نافذة إضافة/تعديل موعد طبي: نوع الموعد والطبيب، الملف الطبي، الموقع، التاريخ والوقت والتنبيه المسبق، والتعليمات. */
export default function AddAppointmentScreen() {
  const colors = useColors();
  const { id } = useLocalSearchParams<{ id?: string }>();
  const { snapshot, addAppointment, replaceItem } = useStore();
  const existing = useMemo(() => (id ? snapshot.items.find((item) => item.id === id && item.type === 'appointment') : undefined), [id, snapshot.items]);
  const isEditing = Boolean(existing);
  const records = snapshot.profile?.hospitalRecords ?? [];

  const [title, setTitle] = useState(existing?.title ?? '');
  const [doctor, setDoctor] = useState(existing?.detail ?? '');
  const [location, setLocation] = useState(existing?.location ?? '');
  const [notes, setNotes] = useState(existing?.notes ?? '');
  const [date, setDate] = useState(() => (existing ? new Date(existing.time) : new Date()));
  const [leadTime, setLeadTime] = useState<ReminderLeadTime>(existing ? matchingLeadTime(existing.reminderLeadTime) : 'twoHours');
  const [recordID, setRecordID] = useState<string | undefined>(existing?.hospitalRecordID);
  /** خطوة اختيار طريقة الإدخال (لصق، صوت، يدوي) تسبق النموذج عند إضافة موعد جديد. */
  const [phase, setPhase] = useState<'choose' | 'form'>(existing ? 'form' : 'choose');
  const [listening, setListening] = useState(false);
  const [heard, setHeard] = useState('');
  const stopDictation = useRef<(() => void) | null>(null);
  const voiceAvailable = isVoiceRecognitionAvailable();

  useEffect(() => () => stopDictation.current?.(), []);

  const canSave = title.trim().length > 0;
  // عند التعديل نسمح بتاريخ الموعد الأصلي حتى لو كان في الماضي.
  const minDate = useMemo(() => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    if (!existing) return today;
    const original = new Date(existing.time);
    return original < today ? original : today;
  }, [existing]);

  /** يحلل النص (رسالة ملصقة أو كلام منطوق) ويملأ الحقول ثم ينتقل إلى النموذج للمراجعة. */
  const applyText = (text: string): boolean => {
    const parsed = parseAppointmentText(text);
    if (!parsed) {
      Alert.alert('لم نفهم تفاصيل الموعد', 'تأكد أن النص أو الكلام يحوي تخصص الموعد أو مكانه مع يومه أو وقته، أو أدخل الموعد يدوياً.');
      return false;
    }
    setTitle(`موعد ${parsed.specialty}`);
    if (parsed.location) setLocation(parsed.location);
    setDate(parsed.date);
    if (parsed.attachedURL && !notes.trim()) setNotes(`رابط من الرسالة: ${parsed.attachedURL}`);
    setPhase('form');
    return true;
  };

  const pasteFromClipboard = async () => {
    const text = await Clipboard.getStringAsync();
    if (!text.trim()) {
      Alert.alert('الحافظة فارغة', 'انسخ رسالة الموعد أولاً ثم اضغط «لصق».');
      return;
    }
    applyText(text);
  };

  /** تسجيل صوتي: يعرض ما سُمع مباشرة، وعند الانتهاء يحلل النص النهائي. */
  const toggleVoice = async () => {
    if (listening) {
      stopDictation.current?.();
      return;
    }
    setHeard('');
    let finalText = '';
    const stop = await startDictation((event) => {
      if (event.kind === 'partial' || event.kind === 'final') {
        finalText = event.transcript;
        setHeard(event.transcript);
      } else if (event.kind === 'error') {
        setListening(false);
        Alert.alert('تعذّر التسجيل', event.message);
      } else {
        setListening(false);
        if (finalText.trim()) applyText(finalText);
      }
    });
    stopDictation.current = stop;
    setListening(Boolean(stop));
  };

  /** عند اختيار ملف طبي والموقع فارغ أو يساوي مستشفى الملف السابق، يُملأ الموقع باسم المستشفى. */
  const chooseRecord = (next: string | undefined) => {
    const trimmed = location.trim();
    const previousName = records.find((r) => r.id === recordID)?.hospitalName;
    if (!trimmed || trimmed === previousName) setLocation(records.find((r) => r.id === next)?.hospitalName ?? '');
    setRecordID(next);
  };

  const showHelp = () =>
    Alert.alert('إرشادات سريعة', 'اكتب نوع الموعد واسم الطبيب، واختر الملف الطبي للمستشفى ليظهر رقم ملفك مع الموعد. أضف عنوان العيادة ليظهر زر الخريطة، والتنبيه المسبق يصلك قبل الموعد بالمدة المختارة.');

  const save = () => {
    const trimmedLocation = location.trim();
    const trimmedNotes = notes.trim();
    const seconds = leadTimeSeconds(leadTime);
    if (existing) {
      const updated: ReminderItem = { ...existing, title: title.trim(), detail: doctor.trim(), time: isoDate(date) };
      if (trimmedLocation) updated.location = trimmedLocation;
      else delete updated.location;
      if (trimmedNotes) updated.notes = trimmedNotes;
      else delete updated.notes;
      if (seconds != null) updated.reminderLeadTime = seconds;
      else delete updated.reminderLeadTime;
      if (recordID) updated.hospitalRecordID = recordID;
      else delete updated.hospitalRecordID;
      replaceItem(updated);
    } else {
      addAppointment({ title, detail: doctor, time: date, location: trimmedLocation, notes: trimmedNotes, reminderLeadTime: seconds, hospitalRecordID: recordID });
    }
    router.back();
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader
        title={isEditing ? 'تعديل الموعد' : 'إضافة موعد'}
        backIcon="close"
        trailing={
          <Pressable onPress={showHelp} accessibilityLabel="إرشادات" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="help-circle-outline" size={24} color={colors.textSecondary} />
          </Pressable>
        }
      />
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled">
          {phase === 'choose' ? (
            <Card>
              <CardHeader title="كيف تريد إضافة الموعد؟" icon="calendar-outline" tint={colors.appointment} />
              <T size={13} color={colors.textSecondary} style={{ marginBottom: 10 }}>
                اختر الطريقة الأسهل لك، وسنعبّئ بيانات الموعد تلقائياً لتراجعها قبل الحفظ.
              </T>
              <MethodRow icon="clipboard-outline" tint={colors.success} title="لصق نص الرسالة" subtitle="انسخ رسالة التذكير من «موعدي» أو صحتي ثم اضغط لصق" onPress={pasteFromClipboard} />
              <Divider />
              {voiceAvailable ? (
                <>
                  <MethodRow
                    icon={listening ? 'stop' : 'mic'}
                    tint={colors.alert}
                    title={listening ? 'إيقاف التسجيل' : 'بالصوت'}
                    subtitle={listening ? heard || 'تحدث بوضوح: التخصص، المكان، اليوم والساعة' : 'مثال: «موعد عيادة الأسنان في مستشفى الملك فهد يوم الأحد الساعة ٥ مساءً»'}
                    onPress={toggleVoice}
                  />
                  <Divider />
                </>
              ) : null}
              <MethodRow icon="create-outline" tint={colors.warning} title="إدخال يدوي" subtitle="اكتب بيانات الموعد بنفسك" onPress={() => setPhase('form')} />
            </Card>
          ) : null}

          {phase === 'form' ? (
            <>
          <Card>
            <CardHeader title="معلومات الموعد" icon="medkit-outline" tint={colors.appointment} />
            <View style={{ gap: 10 }}>
              <Field icon="text-outline" placeholder="نوع الموعد (مثال: مراجعة طبيب الأسنان)" value={title} onChangeText={setTitle} />
              <Field icon="person-outline" placeholder="اسم الطبيب والتخصص" value={doctor} onChangeText={setDoctor} />
            </View>
            <Divider />
            <FormRow icon="folder-outline" title="الملف الطبي">
              <View />
            </FormRow>
            {records.length === 0 ? (
              <T size={12} color={colors.textSecondary}>
                أضف ملفاتك الطبية (المستشفى ورقم الملف) من «ملفي الطبي» ليظهر رقم الملف مع الموعد.
              </T>
            ) : (
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                <Chip title="بدون" selected={!recordID} onPress={() => chooseRecord(undefined)} tint={colors.appointment} />
                {records.map((record) => (
                  <Chip key={record.id} title={hospitalRecordSummary(record) || 'ملف طبي'} selected={recordID === record.id} onPress={() => chooseRecord(record.id)} tint={colors.appointment} />
                ))}
              </View>
            )}
          </Card>

          <Card>
            <CardHeader title="الموقع" icon="location-outline" tint={colors.success} />
            <Field icon="business-outline" placeholder="اسم العيادة أو المستشفى والحي" value={location} onChangeText={setLocation} />
            {location.trim().length > 0 && (
              <>
                <Divider />
                <Pressable onPress={() => openLocationInMaps(location.trim())} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
                  <Ionicons name="map-outline" size={18} color={colors.success} />
                  <T weight="semibold" size={14} color={colors.success}>
                    معاينة الموقع على الخريطة
                  </T>
                </Pressable>
              </>
            )}
          </Card>

          <Card>
            <CardHeader title="التاريخ والوقت" icon="calendar-outline" tint={colors.warning} />
            <DateTimeRows value={date} onChange={setDate} minDate={minDate} />
            <Divider />
            <FormRow icon="notifications-outline" title="تنبيه قبل الموعد">
              <View />
            </FormRow>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {leadTimeOptions.map((option) => (
                <Chip key={option} title={leadTimeTitles[option]} selected={leadTime === option} onPress={() => setLeadTime(option)} tint={colors.warning} />
              ))}
            </View>
          </Card>

          <Card>
            <CardHeader title="تعليمات" icon="checkmark-done-outline" tint={colors.primary} />
            <Field icon="document-text-outline" placeholder="مثال: صيام ٨ ساعات قبل الموعد" value={notes} onChangeText={setNotes} />
          </Card>
            </>
          ) : null}
        </ScrollView>

        {phase === 'form' ? (
          <View style={{ padding: metrics.screenMargin }}>
            <PrimaryButton title={isEditing ? 'حفظ التعديلات' : 'حفظ الموعد'} icon="checkmark" tint={colors.primary} onPress={save} disabled={!canSave} />
          </View>
        ) : null}
      </KeyboardAvoidingView>
    </View>
  );
}

/** صف طريقة إدخال: أيقونة ملونة، عنوان، وشرح قصير. */
function MethodRow({ icon, tint, title, subtitle, onPress }: { icon: IconName; tint: string; title: string; subtitle: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={20} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15}>{title}</T>
        <T size={12} color={colors.textSecondary}>{subtitle}</T>
      </View>
      <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
    </Pressable>
  );
}
