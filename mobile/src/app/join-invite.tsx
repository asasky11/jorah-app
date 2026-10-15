import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, TextInput } from 'react-native';

import { InlineError } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Ionicons, PrimaryButton, T } from '@/components/ui';
import { errorMessage, inviteCodeFromScanned, linkErrorMessages, resolveInvite, sanitizeCodeInput } from '@/lib/careShare';
import { useStore } from '@/lib/store';
import { fonts, metrics, useColors } from '@/theme';

/**
 * نافذة الانضمام كشريك رعاية (JoinPatientWindow في PatientLocationView.swift): مسح رمز QR أو لصق الرابط/الرمز،
 * ثم التحقق منه في السحاب والانتقال إلى شاشة المشاركة والتفويض. يصل `code` جاهزاً من رابط jorah://invite.
 */
export default function JoinInviteScreen() {
  const colors = useColors();
  const { code: initialCode } = useLocalSearchParams<{ code?: string }>();
  const { account } = useStore();
  const uid = account?.uid ?? null;
  const [code, setCode] = useState(() => (initialCode ? inviteCodeFromScanned(initialCode) ?? initialCode : ''));
  const [isResolving, setResolving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const autoResolved = useRef(false);
  const canLink = inviteCodeFromScanned(code) !== null && !isResolving;

  const resolve = async (value: string) => {
    const normalized = inviteCodeFromScanned(value);
    if (!normalized) {
      setError(linkErrorMessages.notFound);
      return;
    }
    setResolving(true);
    setError(null);
    try {
      const invite = await resolveInvite(normalized, uid);
      router.push({ pathname: '/share-authorization', params: { code: invite.code } });
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setResolving(false);
    }
  };

  // رمز وصل جاهزاً من رابط الدعوة: يُتحقق منه مباشرة دون خطوة إضافية.
  useEffect(() => {
    if (!initialCode || autoResolved.current || !inviteCodeFromScanned(initialCode)) return;
    autoResolved.current = true;
    resolve(initialCode);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [initialCode]);

  const onChange = (value: string) => {
    const parsed = inviteCodeFromScanned(value);
    setCode(parsed ?? sanitizeCodeInput(value));
    setError(null);
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScreenHeader title="الانضمام كشريك رعاية" backIcon="close" />
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: metrics.screenMargin, gap: 14 }}>
        <T size={13} color={colors.textSecondary}>
          امسح رمز الدعوة الذي يعرضه المريض، أو الصق رابط الدعوة/الرمز هنا. الرابط صالح لعشر دقائق ولمرة واحدة.
        </T>

        {Platform.OS !== 'web' && (
          <Pressable
            accessibilityRole="button"
            onPress={() => {
              setError(null);
              router.push('/scan-invite');
            }}
            style={{ height: 48, borderRadius: metrics.innerRadius, backgroundColor: colors.success + '1F', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8 }}
          >
            <Ionicons name="qr-code-outline" size={20} color={colors.success} />
            <T weight="bold" size={15} color={colors.success}>
              مسح رمز QR بالكاميرا
            </T>
          </Pressable>
        )}

        <TextInput
          value={code}
          onChangeText={onChange}
          placeholder="الصق رابط الدعوة أو الرمز"
          placeholderTextColor={colors.textSecondary}
          autoCapitalize="none"
          autoCorrect={false}
          keyboardType={Platform.OS === 'ios' ? 'ascii-capable' : 'visible-password'}
          style={{ height: 52, borderRadius: metrics.innerRadius, backgroundColor: colors.field, textAlign: 'center', fontFamily: fonts.semibold, fontSize: 17, color: colors.textPrimary, direction: 'ltr' }}
        />

        <InlineError message={error} />

        <PrimaryButton title={isResolving ? 'جارٍ التحقق من الرمز…' : 'متابعة'} icon="shield-checkmark-outline" loading={isResolving} disabled={!canLink} onPress={() => resolve(code)} />

        <T size={13} color={colors.textSecondary}>
          قبل إتمام الربط تظهر شاشة المشاركة والتفويض: ما سيُشارك معك من بيانات المريض، وما يراه عنك، وموافقتك.
        </T>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}
