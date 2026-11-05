import { Cairo_400Regular, Cairo_600SemiBold, Cairo_700Bold, useFonts } from '@expo-google-fonts/cairo';
import { Stack, usePathname } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import { useEffect } from 'react';
import { View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';

import { AppLockOverlay } from '@/components/LockScreen';
import { AppointmentPrompts } from '@/components/appointments/AppointmentPrompts';
import { BugReportModal } from '@/components/BugReportModal';
import { SurveyPrompt } from '@/components/SurveyPrompt';
import { useCarePublisher } from '@/lib/carePublisher';
import { useFollowerWatcher, useInviteLinkHandler } from '@/lib/careShare';
import { useAppHealth } from '@/lib/appHealth';
import { refreshSideEffectsFor } from '@/lib/drugSideEffects';
import { useCalendarSync } from '@/lib/calendarSync';
import { useDoseCheckIns } from '@/lib/doseCheckIn';
import { useNotificationAgent } from '@/lib/notificationAgent';
import { usePatientLocationPublisher } from '@/lib/locationShare';
import { useSFDAAlertsWatcher } from '@/lib/sfdaAlerts';
import { useUsageStats } from '@/lib/usageStats';
import { StoreProvider, useStore } from '@/lib/store';
import { AppearanceContext, useColors, useScheme } from '@/theme';

SplashScreen.preventAutoHideAsync();

export default function RootLayout() {
  const [fontsLoaded] = useFonts({ Cairo_400Regular, Cairo_600SemiBold, Cairo_700Bold });
  return (
    <SafeAreaProvider>
      <StoreProvider>{fontsLoaded ? <RootNavigator /> : null}</StoreProvider>
    </SafeAreaProvider>
  );
}

/** التنقل حسب الحالة: الترحيب ← الدخول ← إعداد الملف ← التطبيق (كما في ContentView في iOS). */
function RootNavigator() {
  const { settings, snapshot } = useStore();
  // كما في ContentView في iOS: تفضيل الإعدادات أولاً، ثم «الواجهة الفاتحة» من الملف الطبي، وإلا النظام.
  const appearance = settings.appearance !== 'system' ? settings.appearance : snapshot.profile?.prefersLightInterface ? 'light' : 'system';
  return (
    <AppearanceContext.Provider value={appearance}>
      <ThemedNavigator />
    </AppearanceContext.Provider>
  );
}

/** الخدمات الخلفية التي تعيش مع جذر التطبيق (مراقبة الموقع ونشره، نشر ملخص الرعاية، متابعة الشركاء، روابط الدعوة). */
function RootServices() {
  const { account, settings, snapshot, owner } = useStore();
  const pathname = usePathname();
  useAppHealth({ uid: account?.uid ?? null, enabled: settings.shareAnonymousAnalytics, route: pathname });
  useUsageStats({ uid: account?.uid ?? null, enabled: settings.shareAnonymousAnalytics });
  const doseCheckIns = useDoseCheckIns(owner);
  // الأعراض الجانبية من نشرات FDA الرسمية لأدوية المستخدم المجدولة (تُحفظ محلياً وتتجدد شهرياً).
  const medicationNames = snapshot.medications.map((medication) => medication.name).join('|');
  useEffect(() => {
    if (medicationNames) refreshSideEffectsFor(medicationNames.split('|')).catch(() => undefined);
  }, [medicationNames]);
  useNotificationAgent({ snapshot, doseCheckIns, enabled: Boolean(owner) });
  usePatientLocationPublisher();
  useCarePublisher();
  useFollowerWatcher();
  useInviteLinkHandler();
  useSFDAAlertsWatcher();
  useCalendarSync();
  return null;
}

function ThemedNavigator() {
  const { isReady, hasCompletedOnboarding, account, snapshot, settings } = useStore();
  const colors = useColors();
  const scheme = useScheme();
  const hasProfile = Boolean(snapshot.profile);

  useEffect(() => {
    if (isReady) SplashScreen.hideAsync();
  }, [isReady]);

  if (!isReady) return null;

  return (
    // الواجهة عربية أولاً: كل الصفوف تبدأ من اليمين حتى على جهاز بلغة إنجليزية.
    <View style={{ flex: 1, direction: 'rtl', backgroundColor: colors.background }}>
      <StatusBar style={scheme === 'dark' ? 'light' : 'dark'} />
      <Stack screenOptions={{ headerShown: false, contentStyle: { backgroundColor: colors.background } }}>
        <Stack.Protected guard={!hasCompletedOnboarding}>
          <Stack.Screen name="onboarding" />
        </Stack.Protected>
        <Stack.Protected guard={hasCompletedOnboarding && !account}>
          <Stack.Screen name="login" />
        </Stack.Protected>
        <Stack.Protected guard={hasCompletedOnboarding && Boolean(account) && !hasProfile}>
          <Stack.Screen name="profile-setup" />
        </Stack.Protected>
        <Stack.Protected guard={hasCompletedOnboarding && Boolean(account) && hasProfile}>
          <Stack.Screen name="(tabs)" />
          <Stack.Screen name="add-medication" options={{ presentation: 'modal' }} />
          <Stack.Screen name="add-appointment" options={{ presentation: 'modal' }} />
          <Stack.Screen name="appointment/[id]" />
          <Stack.Screen name="medication/[name]" />
          <Stack.Screen name="drug-catalog" />
          <Stack.Screen name="alerts" />
          <Stack.Screen name="insights" />
          <Stack.Screen name="alzheimer" />
          <Stack.Screen name="medical-profile" />
          <Stack.Screen name="medical-id" />
          <Stack.Screen name="symptom-log" />
          <Stack.Screen name="doctor-report" />
          <Stack.Screen name="settings" />
          <Stack.Screen name="faq" />
          <Stack.Screen name="caregivers" />
          <Stack.Screen name="add-partner" />
          <Stack.Screen name="invite" />
          <Stack.Screen name="share-authorization" />
          <Stack.Screen name="scan-invite" />
          <Stack.Screen name="join-invite" />
          <Stack.Screen name="patient-location" />
          <Stack.Screen name="safe-zone" />
          <Stack.Screen name="my-location" />
          <Stack.Screen name="health" />
          <Stack.Screen name="assessments" />
          <Stack.Screen name="assessment/[id]" />
        </Stack.Protected>
      </Stack>
      {account ? <RootServices /> : null}
      {account ? <AppointmentPrompts /> : null}
      {account ? <SurveyPrompt /> : null}
      <BugReportModal uid={account?.uid ?? null} />
      <AppLockOverlay enabled={settings.appLockWithBiometrics} />
    </View>
  );
}
