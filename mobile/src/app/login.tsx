import { useState } from 'react';
import { ActivityIndicator, Image, KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Field, Ionicons, PrimaryButton, T } from '@/components/ui';
import { InstallAppButton } from '@/components/InstallAppButton';
import { PolicyModal } from '@/components/PolicyModal';
import { type LegalPolicyKey } from '@/lib/legalPolicies';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

type Mode = 'signIn' | 'register';

/** تسجيل الدخول أو إنشاء حساب بالبريد على Firebase نفسه الذي يستخدمه تطبيق iOS. */
export default function Login() {
  const colors = useColors();
  const { signIn, signInWithGoogle, googleSignInAvailable, register, resetPassword, continueAsGuest, cloudAvailable } = useStore();
  const [mode, setMode] = useState<Mode>('signIn');
  const [shownPolicy, setShownPolicy] = useState<LegalPolicyKey | null>(null);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [googleBusy, setGoogleBusy] = useState(false);
  const [message, setMessage] = useState<{ text: string; isError: boolean } | null>(null);

  const canSubmit = email.includes('@') && password.length >= 6 && (mode === 'signIn' || name.trim().length > 0);

  async function submit() {
    setBusy(true);
    setMessage(null);
    const error = mode === 'signIn' ? await signIn(email, password) : await register(name, email, password);
    setBusy(false);
    if (error) setMessage({ text: error, isError: true });
  }

  async function google() {
    setGoogleBusy(true);
    setMessage(null);
    const error = await signInWithGoogle();
    setGoogleBusy(false);
    if (error) setMessage({ text: error, isError: true });
  }

  async function forgot() {
    if (!email.includes('@')) {
      setMessage({ text: 'اكتب بريدك أولاً ثم اضغط «نسيت كلمة المرور؟».', isError: true });
      return;
    }
    const error = await resetPassword(email);
    setMessage(error ? { text: error, isError: true } : { text: 'أرسلنا رابط إعادة التعيين إلى بريدك.', isError: false });
  }

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }}>
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <View style={{ height: metrics.minTouch, flexDirection: 'row', justifyContent: 'flex-end', paddingHorizontal: metrics.screenMargin }}>
          <Pressable onPress={continueAsGuest} hitSlop={12} style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }} accessibilityLabel="تخطي تسجيل الدخول والمتابعة كضيف">
            <T weight="semibold" color={colors.textSecondary}>
              تخطي
            </T>
            <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
          </Pressable>
        </View>

        <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: 16 }} keyboardShouldPersistTaps="handled">
          <View style={{ alignItems: 'center', gap: 12, paddingTop: 8 }}>
            <Image source={require('../../assets/icon.png')} style={{ width: 64, height: 64, borderRadius: 14 }} accessibilityIgnoresInvertColors />
            <T weight="bold" size={24} center>
              {mode === 'signIn' ? 'تسجيل الدخول' : 'إنشاء حساب جديد'}
            </T>
            <T size={14} color={colors.textSecondary} center>
              يرجى تسجيل الدخول أو إنشاء حساب لمتابعة رعاية صحتك
            </T>
          </View>

          <View style={{ flexDirection: 'row', backgroundColor: colors.field, borderRadius: 22, padding: 4, height: 44 }}>
            {(['signIn', 'register'] as Mode[]).map((option) => (
              <Pressable
                key={option}
                onPress={() => {
                  setMode(option);
                  setMessage(null);
                }}
                style={{ flex: 1, borderRadius: 18, backgroundColor: mode === option ? colors.success : 'transparent', alignItems: 'center', justifyContent: 'center' }}
              >
                <T weight="semibold" size={14} color={mode === option ? '#fff' : colors.textPrimary}>
                  {option === 'signIn' ? 'تسجيل الدخول' : 'إنشاء حساب'}
                </T>
              </Pressable>
            ))}
          </View>

          <View style={{ gap: 12 }}>
            {mode === 'register' && <Field icon="person-outline" placeholder="الاسم" value={name} onChangeText={setName} textContentType="name" />}
            <Field
              icon="mail-outline"
              placeholder="البريد الإلكتروني"
              value={email}
              onChangeText={setEmail}
              keyboardType="email-address"
              autoCapitalize="none"
              autoComplete="email"
            />
            <View>
              <Field
                icon="lock-closed-outline"
                placeholder="كلمة المرور (٦ أحرف على الأقل)"
                value={password}
                onChangeText={setPassword}
                secureTextEntry={!showPassword}
                autoCapitalize="none"
              />
              <Pressable
                onPress={() => setShowPassword(!showPassword)}
                hitSlop={10}
                style={{ position: 'absolute', end: 14, top: 13 }}
                accessibilityLabel={showPassword ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور'}
              >
                <Ionicons name={showPassword ? 'eye-off-outline' : 'eye-outline'} size={22} color={colors.textSecondary} />
              </Pressable>
            </View>
          </View>

          {mode === 'signIn' && (
            <Pressable onPress={forgot} style={{ alignSelf: 'flex-end' }} hitSlop={8}>
              <T size={14} weight="semibold" color={colors.tint}>
                نسيت كلمة المرور؟
              </T>
            </Pressable>
          )}

          {message && (
            <View style={{ flexDirection: 'row', gap: 8, alignItems: 'center' }}>
              <Ionicons name={message.isError ? 'warning' : 'checkmark-circle'} size={18} color={message.isError ? colors.warning : colors.success} />
              <T size={13} color={message.isError ? colors.warning : colors.success} style={{ flex: 1 }}>
                {message.text}
              </T>
            </View>
          )}

          {!cloudAvailable && (
            <T size={12} color={colors.warning} center>
              إعداد Firebase غير مكتمل في هذا الإصدار؛ استخدم «تخطي» للتجربة محلياً.
            </T>
          )}

          <PrimaryButton
            title={mode === 'signIn' ? 'تسجيل الدخول' : 'إنشاء الحساب'}
            icon={mode === 'signIn' ? 'log-in-outline' : 'person-add-outline'}
            onPress={submit}
            disabled={!canSubmit}
            loading={busy}
            height={54}
          />

          {googleSignInAvailable && (
            <>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
                <View style={{ flex: 1, height: 1, backgroundColor: colors.separator }} />
                <T size={13} color={colors.textSecondary}>
                  أو من خلال
                </T>
                <View style={{ flex: 1, height: 1, backgroundColor: colors.separator }} />
              </View>
              <Pressable
                accessibilityRole="button"
                accessibilityLabel="تسجيل الدخول عبر Google"
                onPress={google}
                disabled={googleBusy || busy}
                style={({ pressed }) => ({
                  height: 48,
                  borderRadius: 24,
                  borderWidth: 1,
                  borderColor: colors.separator,
                  backgroundColor: colors.field,
                  opacity: googleBusy ? 0.6 : pressed ? 0.85 : 1,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 8,
                })}
              >
                {googleBusy ? <ActivityIndicator color={colors.textPrimary} /> : <Ionicons name="logo-google" size={20} color={colors.textPrimary} />}
                <T weight="semibold" size={17}>
                  Google
                </T>
              </Pressable>
            </>
          )}

          <T size={11} color={colors.textSecondary} center style={{ marginTop: 12 }}>
            🔒 حسابك نفسه يعمل على تطبيق جرعة في الآيفون، وبياناتك تتزامن بينهما.
          </T>

          <View style={{ flexDirection: 'row', justifyContent: 'center', alignItems: 'center', gap: 8 }}>
            <Pressable onPress={() => setShownPolicy('privacy')} hitSlop={8} accessibilityRole="button">
              <T size={12} weight="semibold" color={colors.success}>
                سياسة الخصوصية
              </T>
            </Pressable>
            <T size={12} color={colors.textSecondary}>
              ·
            </T>
            <Pressable onPress={() => setShownPolicy('terms')} hitSlop={8} accessibilityRole="button">
              <T size={12} weight="semibold" color={colors.success}>
                الشروط والأحكام
              </T>
            </Pressable>
          </View>

          <InstallAppButton compact />
        </ScrollView>
      </KeyboardAvoidingView>
      <PolicyModal policy={shownPolicy} onDismiss={() => setShownPolicy(null)} />
    </SafeAreaView>
  );
}
