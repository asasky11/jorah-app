import { Image, Pressable, StyleSheet, View } from 'react-native';

import { Ionicons, T } from '@/components/ui';
import { useAppLock, useAppLockLifecycle } from '@/lib/appLock';
import { metrics, useColors } from '@/theme';

/**
 * شاشة القفل التي تغطي التطبيق حتى ينجح التحقق، وتعمل حاجباً للمحتوى عندما يكون التطبيق غير نشط
 * (Views/Main/LockScreenView.swift).
 */
export function LockScreen({ isShieldOnly }: { isShieldOnly: boolean }) {
  const colors = useColors();
  const lock = useAppLock();
  return (
    <View
      accessibilityLabel={isShieldOnly ? 'جرعة' : 'التطبيق مقفل'}
      style={[StyleSheet.absoluteFill, { backgroundColor: colors.background, alignItems: 'center', justifyContent: 'center', padding: metrics.screenMargin, zIndex: 1000 }]}
    >
      <View style={{ alignItems: 'center', gap: 18, width: '100%' }}>
        <Image source={require('../../assets/icon.png')} style={{ width: 88, height: 88, borderRadius: 22 }} accessibilityIgnoresInvertColors />
        <T weight="bold" size={32}>
          جرعة
        </T>
        {!isShieldOnly && (
          <>
            <T size={14} color={colors.textSecondary} center>
              التطبيق مقفل لحماية بياناتك الصحية
            </T>
            <Pressable
              accessibilityRole="button"
              disabled={lock.isAuthenticating}
              onPress={() => lock.unlock()}
              style={({ pressed }) => ({
                height: 54,
                width: '100%',
                maxWidth: 280,
                borderRadius: 16,
                backgroundColor: colors.primary,
                opacity: lock.isAuthenticating ? 0.6 : pressed ? 0.85 : 1,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                marginTop: 8,
              })}
            >
              <Ionicons name={lock.biometryIcon} size={20} color="#fff" />
              <T weight="bold" size={16} color="#fff">
                فتح بـ {lock.biometryTitle}
              </T>
            </Pressable>
            {lock.errorMessage ? (
              <T size={13} color={colors.alert} center style={{ paddingHorizontal: 24 }}>
                {lock.errorMessage}
              </T>
            ) : null}
          </>
        )}
      </View>
    </View>
  );
}

/**
 * الغطاء الذي يركّبه جذر التطبيق فوق المحتوى: يدير دورة الحياة ويعرض شاشة القفل أو الحاجب عند الحاجة.
 * الاستخدام في `src/app/_layout.tsx`:
 * `<AppLockOverlay enabled={settings.appLockWithBiometrics} />` كآخر عنصر داخل الحاوية الجذرية.
 */
export function AppLockOverlay({ enabled }: { enabled: boolean }) {
  useAppLockLifecycle(enabled);
  const { isLocked, isShielded } = useAppLock();
  if (!enabled) return null;
  if (isLocked) return <LockScreen isShieldOnly={false} />;
  if (isShielded) return <LockScreen isShieldOnly />;
  return null;
}
