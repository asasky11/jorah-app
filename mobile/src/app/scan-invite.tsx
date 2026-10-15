import { CameraView, useCameraPermissions } from 'expo-camera';
import { router } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Platform, Pressable, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, Ionicons, SecondaryButton, T, type IconName } from '@/components/ui';
import { inviteCodeFromScanned } from '@/lib/careShare';
import { openAppSettings } from '@/lib/maps';
import { metrics, useColors } from '@/theme';

/**
 * صفحة مسح رمز دعوة شريك الرعاية (QRInviteScannerPage.swift + QRScannerView.swift) بكاميرا expo-camera.
 * بعد القراءة تُفتح شاشة المشاركة والتفويض؛ وإلا يعود المستخدم لإدخال الرمز يدوياً.
 */
export default function ScanInviteScreen() {
  const colors = useColors();
  const [permission, requestPermission] = useCameraPermissions();
  const [error, setError] = useState<string | null>(null);
  const [attempt, setAttempt] = useState(0);
  const scanned = useRef(false);
  const supported = Platform.OS !== 'web';

  useEffect(() => {
    if (supported && permission && !permission.granted && permission.canAskAgain) requestPermission();
  }, [permission, requestPermission, supported]);

  const handlePayload = (data: string) => {
    if (scanned.current) return;
    scanned.current = true;
    const code = inviteCodeFromScanned(data);
    if (!code) {
      setError('هذا الرمز ليس رمز دعوة صالحاً من تطبيق جرعة.');
      return;
    }
    router.replace({ pathname: '/share-authorization', params: { code } });
  };

  const retry = () => {
    scanned.current = false;
    setError(null);
    setAttempt((n) => n + 1);
    if (permission && !permission.granted) requestPermission();
  };

  let content;
  if (!supported) {
    content = <StatusCard icon="camera-outline" message="هذا الجهاز لا يدعم مسح الرموز. ارجع واكتب رمز الدعوة يدوياً." />;
  } else if (!permission) {
    content = (
      <View style={{ height: 320, alignItems: 'center', justifyContent: 'center', gap: 12 }}>
        <ActivityIndicator color={colors.success} />
        <T size={14} color={colors.textSecondary}>
          جارٍ تجهيز الكاميرا…
        </T>
      </View>
    );
  } else if (!permission.granted) {
    content = (
      <View style={{ gap: 14 }}>
        <StatusCard icon="camera-outline" message={permission.canAskAgain ? 'لم يُسمح باستخدام الكاميرا. اسمح لجرعة باستخدامها من إعدادات التطبيق، أو اكتب رمز الدعوة يدوياً.' : 'الكاميرا غير مسموح بها لتطبيق جرعة. اسمح باستخدامها من إعدادات التطبيق، أو اكتب رمز الدعوة يدوياً.'} />
        <SecondaryButton title="فتح إعدادات الكاميرا" icon="settings-outline" color={colors.tint} onPress={() => openAppSettings()} />
        <SecondaryButton title="إعادة المحاولة" icon="refresh" color={colors.success} onPress={retry} />
      </View>
    );
  } else if (error) {
    content = (
      <View style={{ gap: 14 }}>
        <StatusCard icon="alert-circle-outline" message={error} />
        <SecondaryButton title="إعادة المحاولة" icon="refresh" color={colors.success} onPress={retry} />
      </View>
    );
  } else {
    content = (
      <View style={{ height: 320, borderRadius: metrics.cardRadius, overflow: 'hidden', borderWidth: 1, borderColor: colors.cardBorder }} accessibilityLabel="معاينة الكاميرا لمسح رمز الدعوة">
        <CameraView
          key={attempt}
          style={{ flex: 1 }}
          facing="back"
          barcodeScannerSettings={{ barcodeTypes: ['qr'] }}
          onBarcodeScanned={(result) => handlePayload(result.data)}
          onMountError={(event) => setError(`تعذّر تشغيل الكاميرا: ${event.message}. يمكنك إعادة المحاولة أو إدخال الرمز يدوياً.`)}
        />
        <View pointerEvents="none" style={{ position: 'absolute', top: 18, bottom: 18, start: 18, end: 18, borderRadius: metrics.cardRadius - 8, borderWidth: 2, borderColor: colors.success }} />
      </View>
    );
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="" backIcon="close" />
      <View style={{ flex: 1, paddingHorizontal: metrics.screenMargin, paddingBottom: 8, gap: 12 }}>
        <View style={{ flex: 1 }} />
        <Ionicons name="qr-code-outline" size={42} color={colors.success} style={{ alignSelf: 'center' }} />
        <T weight="bold" size={22} center>
          مسح رمز الدعوة
        </T>
        <T size={14} color={colors.textSecondary} center style={{ marginBottom: 12 }}>
          وجّه الكاميرا نحو رمز الربط الظاهر على هاتف المريض. بعد قراءته ستراجع تفاصيل المشاركة وتوافق عليها قبل ربط الحساب.
        </T>
        {content}
        <View style={{ flex: 1 }} />
        <T weight="semibold" size={13} color={colors.textSecondary} center>
          لا تتم مشاركة أي بيانات قبل موافقتك في الشاشة التالية.
        </T>
        <Pressable onPress={() => router.back()} style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
          <T weight="semibold" size={14} color={colors.tint}>
            العودة وإدخال الرمز يدوياً
          </T>
        </Pressable>
      </View>
    </View>
  );
}

function StatusCard({ icon, message }: { icon: IconName; message: string }) {
  const colors = useColors();
  return (
    <Card style={{ alignItems: 'center', gap: 12, minHeight: 180, justifyContent: 'center', padding: 20 }}>
      <Ionicons name={icon} size={30} color={colors.warning} />
      <T size={14} color={colors.textSecondary} center>
        {message}
      </T>
    </Card>
  );
}
