import * as Clipboard from 'expo-clipboard';
import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';

import { openLocationInMaps } from '@/components/appointments/AppointmentRow';
import { DateTimeRows, FormRow } from '@/components/appointments/DateTimeRows';
import { leadTimeOptions, leadTimeSeconds, leadTimeTitles, matchingLeadTime, type ReminderLeadTime } from '@/components/appointments/leadTime';
import { ImageTextButtons, imageTextFailureMessage } from '@/components/ImageTextButtons';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Divider, Field, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { fallbackSpecialty, parseAppointmentSMS } from '@/lib/appointmentSMS';
import { findDuplicateAppointment, hospitalRecordSummary, isoDate, type ReminderItem } from '@/lib/model';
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
  const [sms, setSms] = useState('');
  /** ملخص ما تمت تعبئته بعد آخر تحليل ناجح لرسالة الموعد. */
  const [filledSummary, setFilledSummary] = useState<string>();

  const canSave = title.trim().length > 0;
  // عند التعديل نسمح بتاريخ الموعد الأصلي حتى لو كان في الماضي.
  const minDate = useMemo(() => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    if (!existing) return today;
    const original = new Date(existing.time);
    return original < today ? original : today;
  }, [existing]);

  /**
   * يملأ الحقول من رسالة موعد معروفة؛ إن لم تذكر الرسالة وقتاً يبقى الوقت المختار حالياً كما هو.
   * `fromImage`: النص مقروء من صورة شاشة، وقد لا تُقرأ فيه كلمة «موعد» العربية؛ وبما أن المستخدم اختار
   * استيراد موعد فنفترضها إن لم يُفهم النص كما هو.
   */
  const applySMS = (text: string, { silent = false, fromImage = false } = {}) => {
    const parsed = parseAppointmentSMS(text) ?? (fromImage ? parseAppointmentSMS(`موعد\n${text}`) : null);
    if (!parsed) {
      setFilledSummary(undefined);
      if (!silent) {
        Alert.alert(
          'لم يتم التعرّف على الموعد',
          fromImage
            ? 'قرأنا نص الصورة لكن لم نجد فيه تاريخ موعد واضحاً. راجع النص في الحقل وعدّله إن لزم.'
            : 'النص لا يحوي تاريخ موعد واضحاً. تأكد أنك نسخت رسالة الموعد كاملة، أو عدّل النص في الحقل.',
        );
      }
      return;
    }
    setTitle(`موعد ${parsed.specialty}`);
    if (parsed.doctor) setDoctor(parsed.doctor);
    if (parsed.location) setLocation(parsed.location);
    if (parsed.hasTime) setDate(parsed.date);
    else {
      const next = new Date(parsed.date);
      next.setHours(date.getHours(), date.getMinutes(), 0, 0);
      setDate(next);
    }
    if (parsed.notes && !notes.trim()) setNotes(parsed.notes);

    const filled: string[] = [];
    if (parsed.specialty !== fallbackSpecialty) filled.push('التخصص');
    if (parsed.doctor) filled.push('الطبيب');
    if (parsed.location) filled.push('الموقع');
    filled.push(parsed.hasTime ? 'التاريخ والوقت' : 'التاريخ');
    if (parsed.notes) filled.push('الملاحظات');
    setFilledSummary(`تمت تعبئة: ${filled.join('، ')}${parsed.hasTime ? '' : '. لم تذكر الرسالة وقتاً، اضبطه يدوياً.'}`);
  };

  const pasteFromClipboard = async () => {
    const text = await Clipboard.getStringAsync();
    if (!text.trim()) {
      Alert.alert('الحافظة فارغة', 'افتح رسالة الموعد، اضغط عليها مطولاً واختر «نسخ»، ثم عُد واضغط «لصق الرسالة».');
      return;
    }
    setSms(text);
    applySMS(text);
  };

  /** نص صورة شاشة الرسالة يوضع في الحقل ليراجعه المستخدم، ثم يُحلَّل كالرسالة الملصقة. */
  const applyImageText = (text: string) => {
    setSms(text);
    applySMS(text, { fromImage: true });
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
    const duplicate = findDuplicateAppointment(snapshot.items, { title, location: trimmedLocation, time: date, excludingID: existing?.id });
    if (duplicate) {
      const when = new Date(duplicate.time).toLocaleString('ar', { day: 'numeric', month: 'long', hour: 'numeric', minute: '2-digit' });
      Alert.alert('هذا الموعد مضاف مسبقاً', `يوجد موعد «${duplicate.title}» في الوقت نفسه (${when}). لن يُضاف مرة أخرى.`);
      return;
    }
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
          {!isEditing && (
            <Card>
              <CardHeader title="تعبئة تلقائية من رسالة الموعد" icon="mail-unread-outline" tint={colors.appointment} />
              <T size={13} color={colors.textSecondary} style={{ marginBottom: 10 }}>
                الصق رسالة تذكير الموعد (موعدي، صحتي، أو التجمع الصحي) أو صوّرها أو اختر صورة شاشة لها، وستُعبّأ الحقول تلقائياً لتراجعها قبل الحفظ.
              </T>
              <Field
                icon="chatbox-ellipses-outline"
                placeholder="لصق رسالة الموعد"
                value={sms}
                onChangeText={(text) => {
                  setSms(text);
                  if (text.trim().length > 20) applySMS(text, { silent: true });
                }}
                multiline
              />
              {filledSummary ? (
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, marginTop: 8 }}>
                  <Ionicons name="checkmark-circle" size={16} color={colors.success} />
                  <T size={13} weight="semibold" color={colors.success} style={{ flex: 1 }}>
                    {filledSummary}
                  </T>
                </View>
              ) : null}
              <SecondaryButton title="لصق الرسالة" icon="clipboard-outline" color={colors.appointment} onPress={pasteFromClipboard} style={{ marginTop: 10 }} />
              <View style={{ marginTop: 10 }}>
                <ImageTextButtons
                  cameraTitle="تصوير الرسالة"
                  libraryTitle="صورة شاشة"
                  busyText="جارٍ قراءة الرسالة من الصورة…"
                  tint={colors.appointment}
                  onText={applyImageText}
                  onFailure={(reason) => Alert.alert('لم يتم التعرّف على الموعد', imageTextFailureMessage(reason, 'لم نتمكن من قراءة نص في الصورة. جرّب صورة شاشة أوضح لرسالة الموعد.'))}
                />
              </View>
            </Card>
          )}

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
        </ScrollView>

        <View style={{ padding: metrics.screenMargin }}>
          <PrimaryButton title={isEditing ? 'حفظ التعديلات' : 'حفظ الموعد'} icon="checkmark" tint={colors.primary} onPress={save} disabled={!canSave} />
        </View>
      </KeyboardAvoidingView>
    </View>
  );
}
