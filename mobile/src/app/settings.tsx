import * as Clipboard from 'expo-clipboard';
import * as DocumentPicker from 'expo-document-picker';
import * as Haptics from 'expo-haptics';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Image, Linking, Platform, Pressable, ScrollView, Share, View } from 'react-native';

import { CenteredModal, confirm, FormRow, LinkRow, ProfileAvatar, SettingToggle } from '@/components/profile/ProfileForms';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { DELETE_CONFIRMATION_WORD, deleteAccount, deletionErrorMessage, usesPasswordProvider } from '@/lib/accountDeletion';
import { useAppLock } from '@/lib/appLock';
import { auth as firebaseAuth, isFirebaseConfigured } from '@/lib/firebase';
import { HYDRATION_INTERVAL_OPTIONS, hydrationReminderMinutes, hydrationTipOfTheDay, syncHydrationReminders } from '@/lib/hydration';
import { availableProviders, getMapsPreference, preferenceTitles, setMapsPreference, type MapsPreference } from '@/lib/maps';
import { appearanceTitles, minutesLabel, normalizeSnapshot, standardRoutine, toArabicDigits, toneTitles, type AppAppearance, type NotificationTone } from '@/lib/model';
import { currentBuildKey, currentReleaseNote, versionText } from '@/lib/releaseNotes';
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
  const profile = snapshot.profile;
  const appLock = useAppLock();
  const [pickingTone, setPickingTone] = useState(false);
  const [showingAbout, setShowingAbout] = useState(false);
  const [showingWhatsNew, setShowingWhatsNew] = useState(false);
  const [deletingAccount, setDeletingAccount] = useState(false);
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
          <LinkRow icon={toneIcons[settings.tone]} title="صوت التنبيهات" value={toneTitles[settings.tone]} onPress={() => setPickingTone(true)} />
        </Card>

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
          <SettingToggle icon="calendar-outline" title="ربط تقويم الجهاز" subtitle="غير متاح في هذا الإصدار على أندرويد" value={false} disabled onChange={() => {}} />
          <Divider />
          <SettingToggle icon="globe-outline" title="ربط تقويم Google" subtitle="غير متاح في هذا الإصدار على أندرويد" value={false} disabled onChange={() => {}} />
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
          {account && !account.isGuest && (
            <>
              <Divider />
              <Pressable accessibilityRole="button" onPress={() => setDeletingAccount(true)} style={({ pressed }) => ({ opacity: pressed ? 0.7 : 1 })}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
                  <Ionicons name="person-remove-outline" size={20} color={colors.alert} style={{ width: 24, textAlign: 'center' }} />
                  <View style={{ flex: 1, gap: 2 }}>
                    <T size={15} weight="semibold" color={colors.alert}>
                      حذف الحساب
                    </T>
                    <T size={12} color={colors.textSecondary}>
                      يحذف حسابك وكل بياناتك السحابية نهائياً
                    </T>
                  </View>
                  <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
                </View>
              </Pressable>
            </>
          )}
        </Card>

        <Card>
          <CardHeader title="الدعم وعن التطبيق" icon="help-circle" tint={colors.tint} />
          <LinkRow icon="mail-outline" title="تواصل معنا" onPress={() => feedbackMail('تواصل من تطبيق جرعة', '')} />
          <Divider />
          <LinkRow icon="chatbubble-ellipses-outline" title="اقتراح ميزة" onPress={() => feedbackMail('اقتراح ميزة لجرعة', 'أقترح:\n\n')} />
          <Divider />
          <LinkRow icon="bug-outline" title="الإبلاغ عن مشكلة" onPress={() => feedbackMail('مشكلة في تطبيق جرعة', `الإصدار: ${currentBuildKey()}\nالجهاز: ${Platform.OS}\n\nوصف المشكلة:\n`)} />
          <Divider />
          <LinkRow icon="help-buoy-outline" title="الأسئلة الشائعة" onPress={() => Linking.openURL('https://jorah.app/faq').catch(() => inform('تعذّر فتح الرابط.'))} />
          <Divider />
          <LinkRow icon="lock-closed-outline" title="سياسة الخصوصية" onPress={() => Linking.openURL('https://jorah.app/privacy').catch(() => inform('تعذّر فتح الرابط.'))} />
          <Divider />
          <LinkRow icon="information-circle-outline" title="حول جرعة" onPress={() => setShowingAbout(true)} />
          <Divider />
          <LinkRow icon="sparkles-outline" title="ما الجديد في هذا الإصدار" value={currentBuildKey()} onPress={() => setShowingWhatsNew(true)} />
          <Divider />
          <LinkRow icon="star-outline" title="تقييم التطبيق" onPress={() => inform('سيتوفر التقييم بعد نشر التطبيق في Google Play.')} />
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

        <T size={12} color={colors.textSecondary} center style={{ paddingTop: 4 }}>
          {versionText()}
        </T>
      </ScrollView>

      <CenteredModal visible={pickingTone} title="صوت التنبيهات" onDismiss={() => setPickingTone(false)}>
        <View style={{ gap: 8 }}>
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
            خيار «تنبيه منطوق» يرنّ بنغمة النظام في شاشة القفل، ويقرأ نص التذكير بصوت عربي عندما يصل والتطبيق مفتوح. إن كان الهاتف على الصامت فلن يُسمع إلا التنبيه المنطوق.
          </T>
        </View>
      </CenteredModal>

      <DeleteAccountModal
        visible={deletingAccount}
        onDismiss={() => setDeletingAccount(false)}
        onDeleted={async () => {
          setDeletingAccount(false);
          await signOut();
          inform('تم حذف حسابك وكل بياناتك. نأسف لرحيلك، ويمكنك إنشاء حساب جديد في أي وقت.');
        }}
      />

      <CenteredModal visible={showingAbout} title="حول جرعة" onDismiss={() => setShowingAbout(false)}>
        <View style={{ alignItems: 'center', gap: 14 }}>
          <Image source={require('../../assets/icon.png')} style={{ width: 72, height: 72, borderRadius: 18 }} accessibilityIgnoresInvertColors />
          <T weight="bold" size={19}>
            جرعة | Jor&apos;ah
          </T>
          <T size={13} color={colors.textSecondary} center>
            منظّم الأدوية والمواعيد الطبية، مع رعاية مشتركة للعائلة ووضع ميسّر لكبار السن ومرضى الزهايمر. بياناتك الصحية تُحفظ مشفّرة ولا تُشارك مع أي طرف إعلاني.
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
    </View>
  );
}

/** نافذة تأكيد حذف الحساب (DeleteAccountWindow في iOS): شرح ما سيُحذف، كتابة كلمة «حذف»، وكلمة المرور لحسابات البريد. */
function DeleteAccountModal({ visible, onDismiss, onDeleted }: { visible: boolean; onDismiss: () => void; onDeleted: () => Promise<void> }) {
  const colors = useColors();
  const [typedWord, setTypedWord] = useState('');
  const [password, setPassword] = useState('');
  const [deleting, setDeleting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  const needsPassword = usesPasswordProvider(firebaseAuth?.currentUser);
  const cloudAvailable = isFirebaseConfigured && Boolean(firebaseAuth?.currentUser);
  const canDelete = typedWord.trim() === DELETE_CONFIRMATION_WORD && (!needsPassword || password.length > 0) && !deleting && cloudAvailable;

  // تُفرَّغ الحقول عند الإغلاق حتى لا يبقى تأكيد سابق أو كلمة مرور في الذاكرة.
  const dismiss = () => {
    if (deleting) return;
    setTypedWord('');
    setPassword('');
    setErrorMessage(null);
    onDismiss();
  };

  const performDeletion = async () => {
    setDeleting(true);
    setErrorMessage(null);
    try {
      await deleteAccount(needsPassword ? password : null);
      await onDeleted();
    } catch (error) {
      setErrorMessage(deletionErrorMessage(error));
      setDeleting(false);
    }
  };

  const bullets = ['أدويتك وتذكيراتك ومواعيدك وملفك الطبي من السحاب', 'موقعك وتنبيهاتك وسجل الرعاية المشترك', 'ربطك مع شركاء الرعاية وربطهم بك', 'حساب الدخول نفسه؛ يمكنك إنشاء حساب جديد لاحقاً'];

  return (
    <CenteredModal visible={visible} title="حذف الحساب" onDismiss={dismiss}>
      <View style={{ gap: 14 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <Ionicons name="warning" size={18} color={colors.alert} />
          <T size={14} weight="semibold" color={colors.alert} style={{ flex: 1 }}>
            هذا الإجراء نهائي ولا يمكن التراجع عنه.
          </T>
        </View>
        <View style={{ gap: 6 }}>
          {bullets.map((text) => (
            <View key={text} style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8 }}>
              <Ionicons name="remove-circle" size={14} color={colors.alert} style={{ marginTop: 3 }} />
              <T size={14} style={{ flex: 1 }}>
                {text}
              </T>
            </View>
          ))}
        </View>
        <T size={13} color={colors.textSecondary}>
          النسخ على هذا الجهاز تُمسح أيضاً. ملفات التصدير التي حفظتها بنفسك تبقى تحت سيطرتك.
        </T>
        {!cloudAvailable && (
          <T size={13} weight="semibold" color={colors.warning}>
            لا توجد جلسة سحابية لهذا الحساب. سجّل الدخول مجدداً ثم عد إلى هنا.
          </T>
        )}
        <View style={{ gap: 8 }}>
          <T size={13} weight="semibold" color={colors.textSecondary}>
            {`اكتب «${DELETE_CONFIRMATION_WORD}» للتأكيد`}
          </T>
          <Field icon="create-outline" placeholder={DELETE_CONFIRMATION_WORD} value={typedWord} onChangeText={setTypedWord} autoCapitalize="none" autoCorrect={false} editable={!deleting} />
          {needsPassword && <Field icon="lock-closed-outline" placeholder="كلمة المرور لتأكيد هويتك" value={password} onChangeText={setPassword} secureTextEntry autoCapitalize="none" autoCorrect={false} textContentType="password" editable={!deleting} />}
        </View>
        {errorMessage && (
          <T size={13} weight="semibold" color={colors.alert}>
            {errorMessage}
          </T>
        )}
        <PrimaryButton title={deleting ? 'جارٍ حذف الحساب…' : 'حذف الحساب نهائياً'} icon="trash" tint={colors.alert} disabled={!canDelete} loading={deleting} onPress={performDeletion} />
      </View>
    </CenteredModal>
  );
}
