import { Cairo_400Regular, Cairo_600SemiBold, Cairo_700Bold, useFonts } from '@expo-google-fonts/cairo';
import { Stack } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import { useEffect } from 'react';
import { useColorScheme, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';

import { StoreProvider, useStore } from '@/lib/store';
import { useColors } from '@/theme';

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
  const { isReady, hasCompletedOnboarding, account, snapshot } = useStore();
  const colors = useColors();
  const scheme = useColorScheme();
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
        </Stack.Protected>
      </Stack>
    </View>
  );
}
