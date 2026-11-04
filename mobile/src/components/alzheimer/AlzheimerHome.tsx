import * as Haptics from 'expo-haptics';
import { SafeZoneStatusCard } from '@/components/safeZone/SafeZoneStatusCard';
import * as Linking from 'expo-linking';
import { router } from 'expo-router';
import { useEffect, useMemo, useState } from 'react';
import { Alert, Modal, Platform, Pressable, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Ionicons, PillIcon, T, type IconName } from '@/components/ui';
import { feminineColorTitles, normalizedPhoneDigits, patientTip } from '@/lib/alzheimerMode';
import { dayPeriod, formatTime, isDoseActionable, isSameDay, periodAdverbs, periodTitles, relationTitles, upcomingAppointment, type ReminderItem } from '@/lib/model';
import { useStore, useToday } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { useVoiceGuide } from '@/lib/voiceGuide';
import { metrics } from '@/theme';

/** ألوان الواجهة الفاتحة الدافئة الثابتة لكبار السن (لا تتبع المظهر الداكن، كما في iOS). */
const palette = {
  background: '#F9EFE6',
  surface: 'rgba(255,255,255,0.9)',
  ink: '#0E3A5A',
  muted: '#5B6B78',
  takeGreen: '#3E9A5C',
  lateAmber: '#C98A1E',
  callBlue: '#2F6FA8',
  appointment: '#3B6E9E',
  alert: '#D9534F',
  safe: '#2D8A6B',
};

/** بعد هذه المدة من وقت الجرعة دون تأكيد تتحول البطاقة إلى تنبيه ويُعرض زر إبلاغ القريب. */
const LATE_THRESHOLD_MS = 30 * 60 * 1000;

function showMessage(title: string, message: string) {
  if (Platform.OS === 'web') {
    window.alert(`${title}\n${message}`);
    return;
  }
  Alert.alert(title, message, [{ text: 'حسناً' }]);
}

/**
 * شاشة المريض في وضع رعاية الزهايمر الميسّر (AlzheimerHomeView): واجهة فاتحة دافئة بعناصر ضخمة،
 * شريط تطميني باليوم والفترة بالكلمات، بطاقة الجرعة الحالية بصورة الحبة ولونها، وأزرار عملاقة
 * للتناول والاتصال بالقريب والعودة إلى البيت، مع قراءة صوتية للتذكير.
 */
export function AlzheimerHome({ onOpenFullApp, onDisableMode }: { onOpenFullApp?: () => void; onDisableMode: () => void }) {
  const insets = useSafeAreaInsets();
  const { snapshot, settings, markTaken } = useStore();
  const now = useNow();
  const today = useToday(new Date(now));
  const voice = useVoiceGuide();
  const [justTookDose, setJustTookDose] = useState(false);
  const [notifiedDoseID, setNotifiedDoseID] = useState<string | null>(null);
  const [showMemoryBank, setShowMemoryBank] = useState(false);
  const [showCaregiverOptions, setShowCaregiverOptions] = useState(false);

  const profile = snapshot.profile;
  const caregivers = snapshot.caregivers;
  const caregiverName = caregivers.find((c) => c.status === 'active')?.name ?? caregivers[0]?.name ?? 'القريب';
  const caregiverPhone = profile?.caregiverPhone?.trim() || caregivers.find((c) => c.phone?.trim())?.phone || '';
  const dose = today.nextDue;
  const appointment = useMemo(() => upcomingAppointment(snapshot.items, new Date(now)), [snapshot.items, now]);
  const medication = dose ? snapshot.medications.find((m) => m.name === dose.title) : undefined;
  const isLate = dose ? now - new Date(dose.time).getTime() > LATE_THRESHOLD_MS : false;

  useEffect(() => {
    if (!justTookDose) return;
    const timer = setTimeout(() => setJustTookDose(false), 4000);
    return () => clearTimeout(timer);
  }, [justTookDose]);

  const spokenDoseText = (item: ReminderItem) => {
    const color = feminineColorTitles[medication?.color ?? 'white'] ?? 'البيضاء';
    const period = periodTitles[dayPeriod(new Date(item.time))];
    const opening = isLate ? `تأخرت قليلاً عن دواء ${period}.` : `حان وقت دواء ${period}.`;
    return `${opening} خذ الحبة ${color}، ${item.title}. ${patientTip(medication?.instruction)} ثم اضغط الزر الأخضر: أخذت الدواء.`;
  };

  const spokenAppointmentText = (item: ReminderItem) => {
    const time = new Date(item.time);
    const dayWord = isSameDay(time, new Date(now)) ? 'اليوم' : 'غداً';
    let text = `لديك موعد ${dayWord} ${periodAdverbs[dayPeriod(time)]} الساعة ${formatTime(time)}: ${item.title} مع ${item.detail}.`;
    if (item.location) text += ` المكان: ${item.location}.`;
    return `${text} ${caregiverName} على علم بالموعد.`;
  };

  const takeDose = (item: ReminderItem) => {
    voice.stop();
    markTaken(item.id);
    setJustTookDose(true);
    if (Platform.OS !== 'web') Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
  };

  const call = async (phone: string) => {
    const digits = normalizedPhoneDigits(phone);
    if (!digits) {
      showMessage('تعذّر الإجراء', 'لا يوجد رقم هاتف صالح للاتصال.');
      return;
    }
    try {
      await Linking.openURL(`tel:${digits}`);
    } catch {
      showMessage('تعذّر الإجراء', `تعذّر الاتصال على هذا الجهاز. الرقم: ${digits}`);
    }
  };

  /** يفتح الرسائل برسالة جاهزة إلى القريب تخبره بأن الجرعة لم تُؤكَّد بعد. */
  const notifyCaregiver = async (item: ReminderItem) => {
    const digits = normalizedPhoneDigits(caregiverPhone);
    const patient = profile?.name || 'المريض';
    const message = `تنبيه من تطبيق جرعة: لم يؤكد ${patient} تناول ${item.title} المقرر الساعة ${formatTime(new Date(item.time))} حتى الآن. أرجو الاطمئنان عليه.`;
    if (!digits) {
      showMessage('تعذّر الإجراء', 'رقم القريب غير صالح لإرسال الرسالة.');
      return;
    }
    try {
      await Linking.openURL(`sms:${digits}${Platform.OS === 'ios' ? '&' : '?'}body=${encodeURIComponent(message)}`);
      setNotifiedDoseID(item.id);
    } catch {
      showMessage('تعذّر الإجراء', `تعذّر فتح الرسائل على هذا الجهاز. الرقم: ${digits}`);
    }
  };

  const goToClinic = (item: ReminderItem) => {
    const destination = item.location?.trim() || item.title;
    Linking.openURL(`https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(destination)}&travelmode=driving`);
  };

  /** التوجيه مشياً إلى المنزل: إحداثيات النطاق الآمن أولاً، ثم عنوان المنزل من الإعدادات، عبر شاشة «موقعي». */
  const takeMeHome = () => {
    const zone = snapshot.safeZone;
    if (zone?.center) {
      Linking.openURL(`https://www.google.com/maps/dir/?api=1&destination=${zone.center.latitude},${zone.center.longitude}&travelmode=walking`);
      return;
    }
    if (settings.homeAddress?.trim()) {
      Linking.openURL(`https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(settings.homeAddress)}&travelmode=walking`);
      return;
    }
    router.push('/my-location');
  };

  const confirmDisable = () => {
    const message = 'ستعود الواجهة إلى وضعها العادي بكل تفاصيلها. يمكن إعادة التفعيل من الإعدادات أو الملف الطبي.';
    if (Platform.OS === 'web') {
      if (window.confirm(message)) onDisableMode();
      return;
    }
    Alert.alert('إيقاف وضع الزهايمر؟', message, [
      { text: 'تراجع', style: 'cancel' },
      { text: 'إيقاف', style: 'destructive', onPress: onDisableMode },
    ]);
  };

  const date = new Date(now);
  const safeZoneEnabled = Boolean(snapshot.safeZone?.isEnabled);

  return (
    <View style={{ flex: 1, backgroundColor: palette.background }}>
      <ScrollView contentContainerStyle={{ paddingTop: insets.top + 12, paddingBottom: insets.bottom + 24, paddingHorizontal: metrics.screenMargin, gap: 18, maxWidth: 560, width: '100%', alignSelf: 'center' }}>
        {/* شريط تطميني: الحالة واليوم والفترة بالكلمات دون أرقام. */}
        <Pressable
          onPress={() => router.push('/safe-zone')}
          accessibilityRole="button"
          accessibilityHint="يفتح النطاق الآمن"
          style={{ backgroundColor: 'rgba(255,255,255,0.85)', borderRadius: 24, paddingVertical: 18, paddingHorizontal: 12, alignItems: 'center', gap: 8 }}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
            <Ionicons name="home" size={20} color={palette.safe} />
            <T weight="semibold" size={18} color={palette.safe} center>
              {safeZoneEnabled ? 'أنت في المنزل بأمان' : 'يومك بخير'}
            </T>
          </View>
          <T weight="bold" size={34} color={palette.ink} center>
            {date.toLocaleDateString('ar', { weekday: 'long' })} {periodAdverbs[dayPeriod(date)]}
          </T>
        </Pressable>

        {/* بطاقة الجرعة الحالية: زر التناول عند حلول الموعد فقط، وقبله معلومة «دواؤك القادم» بلا زر */}
        {dose && isDoseActionable(dose, now) ? (
          <View style={{ backgroundColor: palette.surface, borderRadius: 28, padding: 18, gap: 14, alignItems: 'center', borderWidth: 2, borderColor: (isLate ? palette.lateAmber : palette.takeGreen) + (isLate ? 'E6' : '80') }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', width: '100%' }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1 }}>
                <Ionicons name={isLate ? 'alert-circle' : 'medkit'} size={20} color={isLate ? palette.lateAmber : palette.muted} />
                <T weight="bold" size={16} color={isLate ? palette.lateAmber : palette.muted} style={{ flex: 1 }}>
                  {isLate ? 'تأخرت عن الدواء، خذه الآن' : 'دواؤك الآن'}
                </T>
              </View>
              <SpeakButton isSpeaking={voice.isSpeaking} onPress={() => voice.speak(spokenDoseText(dose))} />
            </View>

            <View style={{ width: 120, height: 120, borderRadius: 28, backgroundColor: '#F4F6F8', alignItems: 'center', justifyContent: 'center' }}>
              <PillIcon shape={medication?.shape ?? 'round'} color={medication?.color ?? 'white'} size={100} />
            </View>

            <View style={{ alignItems: 'center', gap: 4 }}>
              <T weight="bold" size={28} color={palette.ink} center>
                حبة {periodTitles[dayPeriod(new Date(dose.time))]} ({feminineColorTitles[medication?.color ?? 'white'] ?? 'البيضاء'})
              </T>
              <T size={20} color={palette.muted} center>
                {dose.title} • {formatTime(new Date(dose.time))}
              </T>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginTop: 6 }}>
                <Ionicons name="bulb" size={18} color={palette.ink} />
                <T weight="semibold" size={18} color={palette.ink} center>
                  {patientTip(medication?.instruction)}
                </T>
              </View>
            </View>

            <GiantButton title={justTookDose ? 'أحسنت! تم تسجيل الدواء' : 'أخذت الدواء'} icon="checkmark" tint={palette.takeGreen} disabled={justTookDose} onPress={() => takeDose(dose)} centered />

            {isLate && !!caregiverPhone && notifiedDoseID !== dose.id && (
              <Pressable
                onPress={() => notifyCaregiver(dose)}
                accessibilityRole="button"
                style={({ pressed }) => ({ width: '100%', height: 54, borderRadius: 16, backgroundColor: palette.lateAmber + '1F', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, opacity: pressed ? 0.8 : 1 })}
              >
                <Ionicons name="chatbubble" size={20} color={palette.lateAmber} />
                <T weight="semibold" size={18} color={palette.lateAmber}>
                  أبلغ {caregiverName} بالتأخر
                </T>
              </Pressable>
            )}
          </View>
        ) : dose ? (
          <View accessible style={{ backgroundColor: palette.surface, borderRadius: 28, padding: 18, flexDirection: 'row', alignItems: 'center', gap: 16 }}>
            <View style={{ width: 72, height: 72, borderRadius: 20, backgroundColor: '#F4F6F8', alignItems: 'center', justifyContent: 'center' }}>
              <PillIcon shape={medication?.shape ?? 'round'} color={medication?.color ?? 'white'} size={56} />
            </View>
            <View style={{ flex: 1, gap: 4 }}>
              <T weight="semibold" size={16} color={palette.muted}>
                دواؤك القادم {periodAdverbs[dayPeriod(new Date(dose.time))]}
              </T>
              <T weight="bold" size={26} color={palette.ink}>
                الساعة {formatTime(new Date(dose.time))}
              </T>
              <T size={14} color={palette.muted}>
                سنذكّرك عندما يحين وقته. لا تأخذه الآن.
              </T>
            </View>
          </View>
        ) : (
          <View style={{ backgroundColor: palette.surface, borderRadius: 28, padding: 24, gap: 12, alignItems: 'center' }}>
            <Ionicons name="shield-checkmark" size={56} color={palette.takeGreen} />
            <T weight="bold" size={26} color={palette.ink} center>
              أخذت كل أدوية اليوم
            </T>
            <T size={20} color={palette.muted} center>
              لا يوجد دواء الآن. استرح.
            </T>
          </View>
        )}

        {/* بطاقة الموعد القريب */}
        {appointment && (
          <View style={{ backgroundColor: palette.surface, borderRadius: 28, padding: 18, gap: 14, borderWidth: 2, borderColor: palette.appointment + '80' }}>
            <View style={{ flexDirection: 'row', alignItems: 'center' }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1 }}>
                <Ionicons name="pulse" size={20} color={palette.appointment} />
                <T weight="bold" size={16} color={palette.appointment}>
                  موعدك {isSameDay(new Date(appointment.time), date) ? 'اليوم' : 'غداً'} {periodAdverbs[dayPeriod(new Date(appointment.time))]}
                </T>
              </View>
              <SpeakButton isSpeaking={voice.isSpeaking} onPress={() => voice.speak(spokenAppointmentText(appointment))} />
            </View>
            <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 14 }}>
              <View style={{ minWidth: 96, paddingVertical: 10, borderRadius: 16, backgroundColor: palette.appointment + '1A', alignItems: 'center', gap: 2 }}>
                <T weight="bold" size={28} color={palette.ink}>
                  {formatTime(new Date(appointment.time))}
                </T>
                <T size={14} color={palette.muted}>
                  {new Date(appointment.time).toLocaleDateString('ar', { weekday: 'long' })}
                </T>
              </View>
              <View style={{ flex: 1, gap: 4 }}>
                <T weight="bold" size={24} color={palette.ink}>
                  {appointment.title}
                </T>
                {!!appointment.detail && (
                  <T size={19} color={palette.muted}>
                    {appointment.detail}
                  </T>
                )}
                {!!appointment.location && (
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                    <Ionicons name="location" size={16} color={palette.muted} />
                    <T size={15} color={palette.muted} numberOfLines={2} style={{ flex: 1 }}>
                      {appointment.location}
                    </T>
                  </View>
                )}
              </View>
            </View>
            <GiantButton title="طريقي إلى العيادة" icon="car" tint={palette.appointment} onPress={() => goToClinic(appointment)} centered height={64} />
          </View>
        )}

        <GiantButton
          title={`اتصال بـ${caregiverName}`}
          icon="call"
          tint={palette.callBlue}
          disabled={!caregiverPhone}
          onPress={() => call(caregiverPhone)}
          leading={
            <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: 'rgba(255,255,255,0.25)', alignItems: 'center', justifyContent: 'center' }}>
              <T weight="bold" size={20} color="#fff">
                {caregiverName.slice(0, 1)}
              </T>
            </View>
          }
        />

        <GiantButton title="طريقي إلى البيت" icon="home" tint={palette.lateAmber} onPress={takeMeHome} leading={<Ionicons name="navigate" size={26} color="#fff" />} />

        <SafeZoneStatusCard />

        <View style={{ flexDirection: 'row', gap: 10 }}>
          <CapsuleButton title="من هذا؟" icon="people" onPress={() => setShowMemoryBank(true)} />
          <CapsuleButton title="لمقدم الرعاية" icon="settings" color={palette.muted} onPress={() => setShowCaregiverOptions(true)} />
        </View>
      </ScrollView>

      {/* بنك الذاكرة البصرية «من هذا؟» */}
      <CenteredModal visible={showMemoryBank} title="من هذا؟" onDismiss={() => setShowMemoryBank(false)}>
        {caregivers.length === 0 && (
          <T size={15} color={palette.muted} center style={{ paddingVertical: 24 }}>
            لم يُضَف أقارب بعد. يضيفهم مقدم الرعاية من شاشة شركاء الرعاية.
          </T>
        )}
        {caregivers.map((person) => (
          <View key={person.id} style={{ flexDirection: 'row', alignItems: 'center', gap: 14, padding: 14, borderRadius: 18, backgroundColor: 'rgba(14,58,90,0.05)' }}>
            <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: person.status === 'active' ? palette.safe : palette.muted, alignItems: 'center', justifyContent: 'center' }}>
              <T weight="bold" size={26} color="#fff">
                {person.name.slice(0, 1)}
              </T>
            </View>
            <View style={{ flex: 1, gap: 4 }}>
              <T weight="bold" size={21} color={palette.ink}>
                {person.name}
              </T>
              <T size={18} color={palette.muted}>
                {relationTitles[person.relation] ?? person.relation}
              </T>
            </View>
            {!!person.phone && (
              <Pressable onPress={() => call(person.phone)} accessibilityLabel={`اتصال بـ${person.name}`} style={{ width: 54, height: 54, borderRadius: 27, backgroundColor: palette.callBlue, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="call" size={22} color="#fff" />
              </Pressable>
            )}
          </View>
        ))}
      </CenteredModal>

      {/* خيارات مقدم الرعاية */}
      <CenteredModal visible={showCaregiverOptions} title="خيارات مقدم الرعاية" onDismiss={() => setShowCaregiverOptions(false)}>
        <T size={13} color={palette.muted} center>
          هذه الخيارات لمقدم الرعاية فقط. شاشة المريض تبقى كما هي حتى تختار غير ذلك.
        </T>
        {onOpenFullApp && (
          <OptionRow
            title="فتح التطبيق الكامل"
            subtitle="إدارة الأدوية والمواعيد والشركاء، ثم العودة إلى شاشة المريض"
            icon="grid"
            tint={palette.ink}
            onPress={() => {
              setShowCaregiverOptions(false);
              onOpenFullApp();
            }}
          />
        )}
        <OptionRow
          title="إيقاف وضع الزهايمر"
          subtitle="العودة إلى الواجهة العادية (الوضع الكامل) بشكل دائم"
          icon="extension-puzzle"
          tint={palette.alert}
          onPress={() => {
            setShowCaregiverOptions(false);
            setTimeout(confirmDisable, 200);
          }}
        />
        <Pressable onPress={() => setShowCaregiverOptions(false)} style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
          <T weight="semibold" size={14} color={palette.muted}>
            تراجع
          </T>
        </Pressable>
      </CenteredModal>
    </View>
  );
}

/** زر سماعة دائري يقرأ محتوى البطاقة بصوت مسموع، ويتحول إلى زر إيقاف أثناء الكلام. */
function SpeakButton({ isSpeaking, onPress }: { isSpeaking: boolean; onPress: () => void }) {
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={isSpeaking ? 'إيقاف القراءة' : 'اسمع التذكير'}
      style={({ pressed }) => ({ width: 54, height: 54, borderRadius: 27, backgroundColor: palette.ink, alignItems: 'center', justifyContent: 'center', opacity: pressed ? 0.8 : 1 })}
    >
      <Ionicons name={isSpeaking ? 'stop' : 'volume-high'} size={24} color="#fff" />
    </Pressable>
  );
}

/** زر عملاق بارتفاع 70 نقطة بأيقونة ونص كبير. */
function GiantButton({ title, icon, tint, onPress, disabled, leading, centered, height = 70 }: { title: string; icon: IconName; tint: string; onPress: () => void; disabled?: boolean; leading?: React.ReactNode; centered?: boolean; height?: number }) {
  return (
    <Pressable
      onPress={() => {
        if (Platform.OS !== 'web') Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
        onPress();
      }}
      disabled={disabled}
      accessibilityRole="button"
      style={({ pressed }) => ({
        width: '100%',
        height,
        borderRadius: 20,
        backgroundColor: tint,
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: centered ? 'center' : 'flex-start',
        gap: 14,
        paddingHorizontal: 18,
        opacity: disabled ? 0.5 : pressed ? 0.85 : 1,
        transform: [{ scale: pressed ? 0.98 : 1 }],
      })}
    >
      {centered && <Ionicons name={icon} size={26} color="#fff" />}
      {leading}
      <T weight="bold" size={23} color="#fff" numberOfLines={1} adjustsFontSizeToFit minimumFontScale={0.8} style={centered ? undefined : { flex: 1 }}>
        {title}
      </T>
      {!centered && <Ionicons name={icon} size={24} color="#fff" />}
    </Pressable>
  );
}

function CapsuleButton({ title, icon, onPress, color = palette.ink }: { title: string; icon: IconName; onPress: () => void; color?: string }) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ flex: 1, height: 54, borderRadius: 27, backgroundColor: 'rgba(255,255,255,0.85)', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, opacity: pressed ? 0.8 : 1 })}>
      <Ionicons name={icon} size={20} color={color} />
      <T weight="bold" size={16} color={color} numberOfLines={1}>
        {title}
      </T>
    </Pressable>
  );
}

function OptionRow({ title, subtitle, icon, tint, onPress }: { title: string; subtitle: string; icon: IconName; tint: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: pressed ? 'rgba(14,58,90,0.1)' : 'rgba(14,58,90,0.05)' })}>
      <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={20} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15} color={palette.ink}>
          {title}
        </T>
        <T size={12} color={palette.muted}>
          {subtitle}
        </T>
      </View>
      <Ionicons name="chevron-back" size={16} color={palette.muted} />
    </Pressable>
  );
}

/** نافذة مركزية فاتحة بعنوان وزر إغلاق (CenteredModal في iOS). */
function CenteredModal({ visible, title, onDismiss, children }: { visible: boolean; title: string; onDismiss: () => void; children: React.ReactNode }) {
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onDismiss}>
      <Pressable onPress={onDismiss} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin }}>
        <Pressable onPress={() => {}} style={{ backgroundColor: '#FFFFFF', borderRadius: metrics.cardRadius, maxHeight: '85%' }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', paddingHorizontal: metrics.screenMargin, paddingTop: 12 }}>
            <T weight="bold" size={18} color={palette.ink} style={{ flex: 1 }}>
              {title}
            </T>
            <Pressable onPress={onDismiss} accessibilityLabel="إغلاق" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="close" size={22} color={palette.muted} />
            </Pressable>
          </View>
          <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: 12 }}>{children}</ScrollView>
        </Pressable>
      </Pressable>
    </Modal>
  );
}
