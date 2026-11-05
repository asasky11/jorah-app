import * as Clipboard from 'expo-clipboard';
import * as DocumentPicker from 'expo-document-picker';
import * as Haptics from 'expo-haptics';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Image, Linking, Platform, Pressable, ScrollView, Share, View } from 'react-native';

import { DeleteAccountModal } from '@/components/profile/DeleteAccountModal';
import { CenteredModal, confirm, FormRow, LinkRow, ProfileAvatar, SettingToggle } from '@/components/profile/ProfileForms';
import { InstallAppButton } from '@/components/InstallAppButton';
import { PolicyModal } from '@/components/PolicyModal';
import { SurveyModal } from '@/components/SurveyModal';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { modeDescriptions, modeTitles, useNotificationPlan } from '@/lib/notificationAgent';
import { useAppLock } from '@/lib/appLock';
import { isCalendarSyncAvailable, isStatusProblem, statusText, useCalendarSyncStatus, type CalendarTargetStatus } from '@/lib/calendarSync';
import { type LegalPolicyKey } from '@/lib/legalPolicies';
import { HYDRATION_INTERVAL_OPTIONS, hydrationReminderMinutes, hydrationTipOfTheDay, syncHydrationReminders } from '@/lib/hydration';
import { availableProviders, getMapsPreference, preferenceTitles, setMapsPreference, type MapsPreference } from '@/lib/maps';
import { appearanceTitles, minutesLabel, normalizeSnapshot, standardRoutine, toArabicDigits, toneTitles, type AppAppearance, type NotificationTone } from '@/lib/model';
import { setSpeechVolume, speakArabic } from '@/lib/voiceGuide';
import { currentBuildKey, currentReleaseNote, versionText } from '@/lib/releaseNotes';
import { loadLastSurvey, type LastSurvey } from '@/lib/survey';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

const appearanceIcons: Record<AppAppearance, IconName> = { system: 'contrast', dark: 'moon', light: 'sunny' };
const toneIcons: Record<NotificationTone, IconName> = { system: 'notifications-outline', gentleBell: 'notifications', waterDrops: 'water', softChime: 'musical-note', familiarVoice: 'mic' };
const mapsIcons: Record<MapsPreference, IconName> = { askEveryTime: 'help-circle', googleMaps: 'map', waze: 'car', appleMaps: 'navigate' };
const tones: NotificationTone[] = ['system', 'gentleBell', 'waterDrops', 'softChime', 'familiarVoice'];
const appearances: AppAppearance[] = ['system', 'dark', 'light'];

const inform = (message: string) => (Platform.OS === 'web' ? window.alert(message) : Alert.alert('معلومة', message, [{ text: 'حسناً' }]));

/** شاشة الإعدادات (SettingsView في iOS). */
export default function SettingsScreen() {
  const colors = useColors();
  const { settings, updateSettings, snapshot, saveProfile, account, signOut, replaceSnapshot } = useStore();
  const [deletingAccount, setDeletingAccount] = useState(false);
  const calendarSync = useCalendarSyncStatus();
  const profile = snapshot.profile;
  const appLock = useAppLock();
  const [pickingTone, setPickingTone] = useState(false);
  const [showingAbout, setShowingAbout] = useState(false);
  const [shownPolicy, setShownPolicy] = useState<LegalPolicyKey | null>(null);
  const [showingWhatsNew, setShowingWhatsNew] = useState(false);
  const [takingSurvey, setTakingSurvey] = useState(false);
  const [lastSurvey, setLastSurvey] = useState<LastSurvey | null>(null);
  useEffect(() => {
    loadLastSurvey().then(setLastSurvey);
  }, []);
  const [mapsPreference, setMapsPref] = useState<MapsPreference>(getMapsPreference());
  const alzheimer = Boolean(profile?.isAlzheimerModeEnabled);
  const routine = profile?.routine ?? standardRoutine;

  // تذكيرات الماء تُعاد جدولتها مع كل تغيير في التفعيل أو الفاصل أو الروتين.
  useEffect(() => {
    syncHydrationReminders({ isEnabled: settings.waterReminders, intervalHours: settings.waterIntervalHours, routine, tone: settings.tone });
  }, [settings.waterReminders, settings.waterIntervalHours, settings.tone, routine]);

  const waterTimes = hydrationReminderMinutes({ isEnabled: true, intervalHours: settings.waterIntervalHours, routine, tone: settings.tone })
    .map(minutesLabel)
    .join('، ');

  const toggleAppLock = async (isOn: boolean) => {
    if (!isOn) {
      updateSettings({ appLockWithBiometrics: false });
      return;
    }
    if (!appLock.canAuthenticate) {
      inform('لا يمكن تفعيل القفل: عيّن رمز قفل للجهاز أو سجّل البصمة من إعدادات النظام أولاً.');
      return;
    }
    if (await appLock.verifyBeforeEnabling()) {
      updateSettings({ appLockWithBiometrics: true });
      inform(`تم تفعيل قفل التطبيق. سيُطلب ${appLock.biometryTitle} عند فتح التطبيق وبعد العودة من الخلفية.`);
    } else if (appLock.errorMessage) {
      inform(appLock.errorMessage);
    }
  };

  const toggleAlzheimer = (isOn: boolean) => {
    saveProfile(isOn ? { isAlzheimerModeEnabled: true, prefersLightInterface: true } : { isAlzheimerModeEnabled: false });
    if (isOn) updateSettings({ appearance: 'light' });
  };

  const exportBackup = async () => {
    const json = JSON.stringify(snapshot, null, 2);
    try {
      await Share.share({ title: 'نسخة احتياطية من جرعة', message: json });
    } catch {
      await Clipboard.setStringAsync(json);
      inform('نُسخت النسخة الاحتياطية إلى الحافظة؛ احفظها في ملف آمن.');
    }
  };

  const importBackup = async () => {
    try {
      const result = await DocumentPicker.getDocumentAsync({ type: ['application/json', 'text/plain', '*/*'], copyToCacheDirectory: true });
      if (result.canceled) return;
      const asset = result.assets[0];
      const text = asset.file ? await asset.file.text() : await (await fetch(asset.uri)).text();
      const parsed = normalizeSnapshot(JSON.parse(text));
      if (!Array.isArray(parsed.items) || !Array.isArray(parsed.medications)) throw new Error('bad');
      confirm(
        'استعادة النسخة؟',
        `ستُستبدل بياناتك الحالية بالنسخة (${toArabicDigits(parsed.medications.length)} دواء و${toArabicDigits(parsed.items.length)} تذكير).`,
        'استعادة',
        () => replaceSnapshot(parsed),
        true
      );
    } catch {
      inform('تعذّرت قراءة الملف. اختر ملف نسخة احتياطية صادراً من جرعة.');
    }
  };

  useEffect(() => {
    setSpeechVolume(settings.soundVolume ?? 1);
  }, [settings.soundVolume]);

  const stepVolume = (delta: number) => {
    const next = Math.min(1, Math.max(0.1, Math.round(((settings.soundVolume ?? 1) + delta) * 10) / 10));
    updateSettings({ soundVolume: next });
    setSpeechVolume(next);
    speakArabic('هكذا يُسمع صوت التذكير.');
  };

  const selectTone = (tone: NotificationTone) => {
    if (Platform.OS !== 'web') Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    updateSettings({ tone });
    setPickingTone(false);
  };

  const feedbackMail = (subject: string, body: string) => Linking.openURL(`mailto:support@jorah.app?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}`).catch(() => inform('لا يوجد تطبيق بريد على هذا الجهاز. راسلنا على support@jorah.app'));

  const providerText = account?.isGuest ? 'ضيف • بيانات تجريبية' : account?.email ?? 'البريد الإلكتروني';

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="الإعدادات" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false} keyboardShouldPersistTaps="handled">
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          <ProfileAvatar photoData={profile?.photoData} size={56} />
          <View style={{ flex: 1, gap: 4 }}>
            <T weight="bold" size={16}>
              {profile?.name || account?.displayName || 'مستخدم جرعة'}
            </T>
            <T size={13} color={colors.textSecondary} numberOfLines={1}>
              {providerText}
            </T>
          </View>
        </Card>

        <InstallAppButton />

        <Card>
          <CardHeader title="التنبيهات والأدوية" icon="notifications" tint={colors.warning} />
          <SettingToggle icon="medkit-outline" title="إشعارات الأدوية" value={settings.medicationNotifications} onChange={(v) => updateSettings({ medicationNotifications: v })} />
          <Divider />
          <SettingToggle icon="pulse-outline" title="إشعارات المواعيد" value={settings.appointmentNotifications} onChange={(v) => updateSettings({ appointmentNotifications: v })} />
          <Divider />
          <SettingToggle icon="cube-outline" title="التذكير بإعادة التعبئة" value={settings.refillReminders} onChange={(v) => updateSettings({ refillReminders: v })} />
          <Divider />
          <SettingToggle icon="alert-circle-outline" title="تنبيهات حساسة للوقت" subtitle="تظهر فوراً وتتخطى ملخص الإشعارات" value={settings.timeSensitiveAlerts} onChange={(v) => updateSettings({ timeSensitiveAlerts: v })} />
          <Divider />
          <SettingToggle icon="bulb-outline" title="إشعارات مساعد الرعاية" subtitle="عند اكتشاف خلل أو تعديل الجدول، وملخص يومي صباحاً" value={settings.assistantNotifications} onChange={(v) => updateSettings({ assistantNotifications: v })} />
          <Divider />
          <SettingToggle icon="megaphone-outline" title="مناسبات التوعية الصحية" subtitle="ثيم وإعلان في شهر سرطان الثدي واليوم العالمي للسكري وغيرها" value={settings.awarenessCampaigns} onChange={(v) => updateSettings({ awarenessCampaigns: v })} />
          <Divider />
          <SettingToggle icon="shield-checkmark-outline" title="تحذيرات هيئة الغذاء والدواء" subtitle="من الموقع الرسمي sfda.gov.sa: ما يخصّ أدويتك فوراً، وتحذيرات الغذاء والدواء العامة مجمّعة" value={settings.sfdaAlerts} onChange={(v) => updateSettings({ sfdaAlerts: v })} />
          <Divider />
          <SettingToggle icon="thermometer-outline" title="تنبيه الحر قبل الجرعة" subtitle="قبل جرعة أدوية الضغط والمدرّات بنصف ساعة عند بلوغ الحرارة ٤٠°م، مع نصيحة بالماء. يرسل موقعاً تقريبياً إلى خدمة الطقس" value={settings.heatAlerts} onChange={(v) => updateSettings({ heatAlerts: v })} />
          <Divider />
          <LinkRow icon={toneIcons[settings.tone]} title="صوت التنبيهات" value={toneTitles[settings.tone]} onPress={() => setPickingTone(true)} />
        </Card>

        <NotificationPlanCard />

        <Card>
          <CardHeader title="تذكير شرب الماء" icon="water" tint={colors.appointment} />
          <SettingToggle icon="water-outline" title="تذكيرات شرب الماء" subtitle="مع رسائل توعية صحية في كل تذكير" value={settings.waterReminders} onChange={(v) => updateSettings({ waterReminders: v })} />
          {settings.waterReminders && (
            <>
              <Divider />
              <FormRow icon="time-outline" title="كل">
                <View style={{ flexDirection: 'row', gap: 6 }}>
                  {HYDRATION_INTERVAL_OPTIONS.map((hours) => {
                    const selected = settings.waterIntervalHours === hours;
                    return (
                      <Pressable key={hours} accessibilityRole="button" accessibilityState={{ selected }} onPress={() => updateSettings({ waterIntervalHours: hours })} style={{ paddingHorizontal: 12, height: 34, borderRadius: 10, backgroundColor: selected ? colors.appointment : colors.field, justifyContent: 'center' }}>
                        <T size={13} weight="semibold" color={selected ? '#fff' : colors.textPrimary}>
                          {hours === 2 ? 'ساعتين' : `${toArabicDigits(hours)} ساعات`}
                        </T>
                      </Pressable>
                    );
                  })}
                </View>
              </FormRow>
              <T size={13} color={colors.textSecondary} style={{ marginTop: 6 }}>
                {waterTimes ? `الأوقات: ${waterTimes}` : 'عدّل أوقات الاستيقاظ والنوم في الملف الطبي لتوزيع التذكيرات.'}
              </T>
            </>
          )}
          <Divider />
          <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 6 }}>
            <Ionicons name="bulb" size={20} color={colors.appointment} style={{ width: 24, textAlign: 'center' }} />
            <View style={{ flex: 1, gap: 2 }}>
              <T size={12} color={colors.textSecondary}>
                نصيحة اليوم
              </T>
              <T size={14}>{hydrationTipOfTheDay()}</T>
            </View>
          </View>
        </Card>

        <Card>
          <CardHeader title="المظهر ونمط الرعاية" icon="color-palette" tint={colors.alert} />
          <View style={{ flexDirection: 'row', gap: 8, paddingVertical: 4 }}>
            {appearances.map((option) => {
              const selected = settings.appearance === option;
              const disabled = alzheimer && option !== 'light';
              return (
                <Pressable key={option} accessibilityRole="button" accessibilityState={{ selected }} disabled={disabled} onPress={() => updateSettings({ appearance: option })} style={{ flex: 1, height: 64, borderRadius: 12, backgroundColor: selected ? colors.primary : colors.field, alignItems: 'center', justifyContent: 'center', gap: 6, opacity: disabled ? 0.4 : 1 }}>
                  <Ionicons name={appearanceIcons[option]} size={20} color={selected ? '#fff' : colors.textPrimary} />
                  <T size={12} weight="semibold" color={selected ? '#fff' : colors.textPrimary}>
                    {appearanceTitles[option]}
                  </T>
                </Pressable>
              );
            })}
          </View>
          <Divider />
          <SettingToggle icon="extension-puzzle-outline" title="وضع رعاية الزهايمر الميسّر" subtitle="واجهة فاتحة بعناصر كبيرة وربط بمقدم الرعاية" value={alzheimer} onChange={toggleAlzheimer} />
          {alzheimer && (
            <>
              <Divider />
              <Field icon="home-outline" placeholder="عنوان المنزل لزر «طريقي إلى البيت»" value={settings.homeAddress} onChangeText={(homeAddress) => updateSettings({ homeAddress })} />
              <T size={13} color={colors.textSecondary} style={{ marginTop: 8 }}>
                احتياطي فقط: إن حُدد موقع المنزل في النطاق الآمن فهو وجهة العودة الدقيقة. وإن تُرك هذا فارغاً أيضاً تُستخدم بطاقة «المنزل» في الخرائط.
              </T>
              <Divider />
              <LinkRow icon="location" title="النطاق الآمن وتتبع الخروج" onPress={() => router.push('/safe-zone')} />
            </>
          )}
        </Card>

        <Card>
          <CardHeader title="التقويم والمواعيد" icon="calendar" tint={colors.appointment} />
          <SettingToggle
            icon="calendar-outline"
            title="ربط تقويم الجهاز"
            subtitle={isCalendarSyncAvailable ? 'تُضاف مواعيدك الطبية إلى تقويم «جرعة» على الجهاز مع تنبيه قبل الموعد' : 'غير متاح في المتصفح'}
            value={settings.appleCalendarSync}
            disabled={!isCalendarSyncAvailable}
            onChange={(v) => updateSettings({ appleCalendarSync: v })}
          />
          <CalendarSyncStatusRow status={calendarSync.statuses.device} isSyncing={calendarSync.isSyncing} />
          <Divider />
          <SettingToggle
            icon="globe-outline"
            title="ربط تقويم Google"
            subtitle={isCalendarSyncAvailable ? 'عبر حساب Google المضاف إلى الهاتف' : 'غير متاح في المتصفح'}
            value={settings.googleCalendarSync}
            disabled={!isCalendarSyncAvailable}
            onChange={(v) => updateSettings({ googleCalendarSync: v })}
          />
          <CalendarSyncStatusRow status={calendarSync.statuses.google} isSyncing={calendarSync.isSyncing} />
          <Divider />
          <SettingToggle icon="sync-outline" title="المزامنة التلقائية" subtitle="مع شركاء الرعاية فور أي تغيير" value={settings.autoSync} onChange={(v) => updateSettings({ autoSync: v })} />
          <Divider />
          <SettingToggle icon="airplane-outline" title="تنبيهات السفر والمنطقة الزمنية" value={settings.travelTimeZoneAlerts} onChange={(v) => updateSettings({ travelTimeZoneAlerts: v })} />
          <Divider />
          <View style={{ gap: 10, paddingVertical: 6 }}>
            <FormRow icon="map-outline" title="تطبيق الخرائط" />
            <View style={{ flexDirection: 'row', gap: 8 }}>
              {(['askEveryTime', ...availableProviders] as MapsPreference[]).map((option) => {
                const selected = mapsPreference === option;
                return (
                  <Pressable
                    key={option}
                    accessibilityRole="button"
                    accessibilityState={{ selected }}
                    onPress={() => {
                      setMapsPref(option);
                      setMapsPreference(option);
                    }}
                    style={{ flex: 1, height: 64, borderRadius: 12, backgroundColor: selected ? colors.appointment : colors.field, alignItems: 'center', justifyContent: 'center', gap: 6 }}
                  >
                    <Ionicons name={mapsIcons[option]} size={20} color={selected ? '#fff' : colors.textPrimary} />
                    <T size={11} weight="semibold" color={selected ? '#fff' : colors.textPrimary} numberOfLines={1}>
                      {preferenceTitles[option]}
                    </T>
                  </Pressable>
                );
              })}
            </View>
            <T size={13} color={colors.textSecondary}>
              {mapsPreference === 'askEveryTime' ? 'عند الضغط على أي زر خريطة تظهر نافذة لاختيار تطبيق الخرائط.' : `تُفتح مواقع العيادات والتوجيه إلى المنزل في ${preferenceTitles[mapsPreference]} مباشرة.`}
            </T>
          </View>
        </Card>

        <Card>
          <CardHeader title="الخصوصية والأمان" icon="shield-checkmark" tint={colors.success} />
          <SettingToggle icon={appLock.biometryIcon} title={`قفل التطبيق بـ ${appLock.biometryTitle}`} subtitle="يُطلب التحقق عند فتح التطبيق وبعد العودة من الخلفية، مع الرجوع إلى رمز الجهاز" value={settings.appLockWithBiometrics} onChange={toggleAppLock} />
          <Divider />
          <SettingToggle icon="locate-outline" title="مشاركة موقعي مع شركاء الرعاية" subtitle="يُرسل تلقائياً عبر السحاب لمن ربط حسابه بك، وفوراً عند الخروج من النطاق الآمن" value={settings.shareLocationWithCaregivers} onChange={(v) => updateSettings({ shareLocationWithCaregivers: v })} />
          <Divider />
          <SettingToggle icon="heart-circle-outline" title="مشاركة بيانات الصحة مع شركاء الرعاية" subtitle="النبض والنوم والأكسجين من الساعة الذكية" value={settings.shareHealthWithCaregivers} onChange={(v) => updateSettings({ shareHealthWithCaregivers: v })} />
          <Divider />
          <SettingToggle icon="bar-chart-outline" title="مشاركة إحصائيات مجهولة الهوية" subtitle="لتحسين التطبيق دون أي بيانات شخصية" value={settings.shareAnonymousAnalytics} onChange={(v) => updateSettings({ shareAnonymousAnalytics: v })} />
          <Divider />
          <View style={{ gap: 8, paddingVertical: 6 }}>
            <FormRow icon="cloud-upload-outline" title="النسخ الاحتياطي" />
            <T size={13} color={colors.textSecondary}>
              صدّر نسخة من كل بياناتك كملف JSON واحفظها في مكان آمن، أو استعد نسخة سابقة صادرة من جرعة.
            </T>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <PrimaryButton title="تصدير نسخة" icon="share-outline" tint={colors.success} height={44} style={{ flex: 1 }} onPress={exportBackup} />
              <PrimaryButton title="استعادة نسخة" icon="download-outline" tint={colors.primary} height={44} style={{ flex: 1 }} onPress={importBackup} />
            </View>
          </View>
        </Card>

        <Card>
          <CardHeader title="الدعم وعن التطبيق" icon="help-circle" tint={colors.tint} />
          <LinkRow icon="mail-outline" title="تواصل معنا" onPress={() => feedbackMail('تواصل من تطبيق جرعة', '')} />
          <Divider />
          <LinkRow icon="chatbubble-ellipses-outline" title="اقتراح ميزة" onPress={() => feedbackMail('اقتراح ميزة لجرعة', 'أقترح:\n\n')} />
          <Divider />
          <LinkRow icon="bug-outline" title="الإبلاغ عن مشكلة" onPress={() => feedbackMail('مشكلة في تطبيق جرعة', `الإصدار: ${currentBuildKey()}\nالجهاز: ${Platform.OS}\n\nوصف المشكلة:\n`)} />
          <Divider />
          <LinkRow icon="help-buoy-outline" title="الأسئلة الشائعة" onPress={() => router.push('/faq')} />
          <Divider />
          <LinkRow icon="lock-closed-outline" title="سياسة الخصوصية" onPress={() => setShownPolicy('privacy')} />
          <Divider />
          <LinkRow icon="document-text-outline" title="الشروط والأحكام" onPress={() => setShownPolicy('terms')} />
          <Divider />
          <LinkRow icon="information-circle-outline" title="حول جرعة" onPress={() => setShowingAbout(true)} />
          <Divider />
          <LinkRow icon="sparkles-outline" title="ما الجديد في هذا الإصدار" value={currentBuildKey()} onPress={() => setShowingWhatsNew(true)} />
          <Divider />
          <LinkRow icon="star-outline" title="استطلاع الرأي" value={lastSurvey ? '★'.repeat(lastSurvey.rating) : null} onPress={() => setTakingSurvey(true)} />
        </Card>

        <Pressable
          accessibilityRole="button"
          onPress={() => confirm('تسجيل الخروج؟', 'ستبقى بياناتك محفوظة على هذا الجهاز ويمكنك الدخول مجدداً في أي وقت.', 'تسجيل الخروج', () => signOut(), true)}
          style={({ pressed }) => ({ opacity: pressed ? 0.8 : 1 })}
        >
          <Card style={{ height: 52, padding: 0, borderRadius: metrics.innerRadius, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8 }}>
            <Ionicons name="log-out-outline" size={20} color={colors.alert} />
            <T weight="bold" size={16} color={colors.alert}>
              تسجيل الخروج
            </T>
          </Card>
        </Pressable>

        <Pressable accessibilityRole="button" onPress={() => setDeletingAccount(true)} style={{ minHeight: 44, alignItems: 'center', justifyContent: 'center' }}>
          <T size={14} weight="semibold" color={colors.alert}>{account?.isGuest ? 'حذف بياناتي من الجهاز' : 'حذف الحساب'}</T>
        </Pressable>
        <DeleteAccountModal visible={deletingAccount} onDismiss={() => setDeletingAccount(false)} />

        <T size={12} color={colors.textSecondary} center style={{ paddingTop: 4 }}>
          {versionText()}
        </T>
      </ScrollView>

      <CenteredModal visible={pickingTone} title="صوت التنبيهات" onDismiss={() => setPickingTone(false)}>
        <View style={{ gap: 8 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 14, height: 50, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
            <Pressable accessibilityRole="button" accessibilityLabel="خفض الصوت" onPress={() => stepVolume(-0.1)} hitSlop={8}>
              <Ionicons name="volume-low-outline" size={22} color={colors.textPrimary} />
            </Pressable>
            <View accessibilityLabel="درجة الصوت" style={{ flex: 1, height: 6, borderRadius: 3, backgroundColor: colors.textSecondary + '33', overflow: 'hidden', flexDirection: 'row-reverse' }}>
              <View style={{ width: `${Math.round((settings.soundVolume ?? 1) * 100)}%`, backgroundColor: colors.success }} />
            </View>
            <Pressable accessibilityRole="button" accessibilityLabel="رفع الصوت" onPress={() => stepVolume(0.1)} hitSlop={8}>
              <Ionicons name="volume-high-outline" size={22} color={colors.textPrimary} />
            </Pressable>
          </View>
          {tones.map((tone) => {
            const selected = settings.tone === tone;
            return (
              <Pressable key={tone} accessibilityRole="button" accessibilityState={{ selected }} onPress={() => selectTone(tone)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 14, height: 50, borderRadius: metrics.innerRadius, backgroundColor: selected ? colors.success + '1F' : colors.field }}>
                <Ionicons name={selected ? 'checkmark-circle' : 'ellipse-outline'} size={20} color={selected ? colors.success : colors.textSecondary} />
                <Ionicons name={toneIcons[tone]} size={18} color={colors.textPrimary} />
                <T size={15} weight={selected ? 'semibold' : 'regular'} style={{ flex: 1 }}>
                  {toneTitles[tone]}
                </T>
                <Ionicons name="volume-medium-outline" size={14} color={colors.textSecondary} />
              </Pressable>
            );
          })}
          <T size={13} color={colors.textSecondary} style={{ marginTop: 6 }}>
            خيار «تنبيه منطوق» يرنّ بنغمة النظام في شاشة القفل، ويقرأ نص التذكير بصوت عربي عندما يصل والتطبيق مفتوح. إن كان الهاتف على الصامت فلن يُسمع إلا التنبيه المنطوق. درجة الصوت أعلاه تخص القراءة المنطوقة داخل التطبيق، أما صوت الإشعار نفسه عند إغلاق التطبيق فيتحكم به صوت الهاتف.
          </T>
        </View>
      </CenteredModal>

      <PolicyModal policy={shownPolicy} onDismiss={() => setShownPolicy(null)} />

      <CenteredModal visible={showingAbout} title="حول جرعة" onDismiss={() => setShowingAbout(false)}>
        <View style={{ alignItems: 'center', gap: 14 }}>
          <Image source={require('../../assets/icon.png')} style={{ width: 72, height: 72, borderRadius: 18 }} accessibilityIgnoresInvertColors />
          <T weight="bold" size={19}>
            جرعة | Jor&apos;ah
          </T>
          <T size={13} color={colors.textSecondary} center>
            جرعة منظّم للأدوية والمواعيد الطبية، مع رعاية مشتركة للعائلة ووضع ميسّر لكبار السن ومرضى الزهايمر. نواكب رؤية المملكة العربية السعودية في تطوير الصحة وجودة الحياة، ونبتكر تجربة صحية رقمية تخدم صحة المريض والقائمين على رعاية مرضاهم. بياناتك الصحية تُحفظ مشفّرة ولا تُشارك مع أي طرف إعلاني.
          </T>
          <T size={12} weight="semibold" color={colors.textSecondary}>
            {versionText()}
          </T>
        </View>
      </CenteredModal>

      <CenteredModal visible={showingWhatsNew} title="ما الجديد" onDismiss={() => setShowingWhatsNew(false)}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <Image source={require('../../assets/icon.png')} style={{ width: 40, height: 40, borderRadius: 10 }} accessibilityIgnoresInvertColors />
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={16}>
              {currentReleaseNote.headline}
            </T>
            <T size={12} color={colors.textSecondary}>
              الإصدار {currentBuildKey()}
            </T>
          </View>
        </View>
        {currentReleaseNote.items.map((item) => (
          <View key={item.id} style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
            <View style={{ width: 36, height: 36, borderRadius: 10, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name={item.icon} size={18} color="#fff" />
            </View>
            <View style={{ flex: 1, gap: 2 }}>
              <T size={14} weight="semibold">
                {item.title}
              </T>
              <T size={12} color={colors.textSecondary}>
                {item.detail}
              </T>
            </View>
          </View>
        ))}
        <PrimaryButton title="رائع" icon="checkmark" tint={colors.primary} height={50} onPress={() => setShowingWhatsNew(false)} />
      </CenteredModal>
      <SurveyModal visible={takingSurvey} uid={account?.uid ?? null} onDismiss={() => setTakingSurvey(false)} onSubmitted={setLastSurvey} />
    </View>
  );
}

/** سطر حالة الربط تحت كل مفتاح (CalendarSyncStatusRow في iOS). */
function CalendarSyncStatusRow({ status, isSyncing }: { status: CalendarTargetStatus; isSyncing: boolean }) {
  const colors = useColors();
  const text = statusText(status);
  if (!text && !isSyncing) return null;
  const problem = isStatusProblem(status);
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8, paddingBottom: 6, paddingStart: 34 }}>
      <Ionicons name={isSyncing ? 'sync-outline' : problem ? 'warning' : 'checkmark-circle'} size={14} color={isSyncing ? colors.textSecondary : problem ? colors.warning : colors.success} style={{ marginTop: 2 }} />
      <T size={12} color={problem ? colors.warning : colors.textSecondary} style={{ flex: 1 }}>
        {isSyncing ? 'جارٍ المزامنة…' : text}
      </T>
    </View>
  );
}

/** بطاقة منسق الإشعارات: الوضع الحالي وأسبابه كما حدده الوكيل من حالة المستخدم واستخدامه (NotificationPlanCard في iOS). */
function NotificationPlanCard() {
  const colors = useColors();
  const plan = useNotificationPlan();
  if (!plan) return null;
  const tint = plan.mode === 'calm' ? colors.success : plan.mode === 'standard' ? colors.tint : plan.mode === 'intensive' ? colors.warning : colors.alert;
  const minutesText = (minutes: number | null) => (minutes === null ? '' : `${toArabicDigits(Math.floor(minutes / 60))}:${toArabicDigits(String(minutes % 60).padStart(2, '0'))}`);
  return (
    <Card>
      <CardHeader title="منسق الإشعارات" icon="notifications-circle" tint={tint} />
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 6 }}>
        <View style={{ paddingHorizontal: 10, paddingVertical: 4, borderRadius: 12, backgroundColor: tint + '24' }}>
          <T size={12} weight="bold" color={tint}>{modeTitles[plan.mode]}</T>
        </View>
        <T size={12} color={colors.textSecondary} style={{ flex: 1 }}>{modeDescriptions[plan.mode]}</T>
      </View>
      <View style={{ gap: 4 }}>
        {plan.reasons.map((reason) => (
          <T key={reason} size={12} color={colors.textSecondary}>• {reason}</T>
        ))}
      </View>
      <Divider />
      <T size={11} color={colors.textSecondary}>
        {[
          plan.preAlertScope !== 'none' ? `تنبيه تمهيدي قبل ${toArabicDigits(plan.preAlertMinutes)} د (${plan.preAlertScope === 'all' ? 'كل الأدوية' : 'الحرجة'})` : 'بلا تنبيه تمهيدي',
          plan.followUpMinutes.length ? `متابعات بعد ${plan.followUpMinutes.map((m) => toArabicDigits(m)).join('/')} د` : 'بلا متابعات',
          plan.quietStartMinutes !== null ? `هدوء ${minutesText(plan.quietStartMinutes)}–${minutesText(plan.quietEndMinutes)}` : 'بلا ساعات هدوء',
          `سقف غير العاجل ${toArabicDigits(plan.dailyCap)}/يوم`,
          plan.useDigest ? `ملخص الساعة ${toArabicDigits(plan.digestHour)}:٠٠` : null,
        ]
          .filter(Boolean)
          .join(' · ')}
      </T>
    </Card>
  );
}
