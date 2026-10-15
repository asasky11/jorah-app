import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import { ActivityIndicator, KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';

import { CaregiverAvatar, InlineError, ToggleRow, roleIcons } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { deletePartnerInvite, errorMessage, linkInvite, resolveInvite, type ResolvedInvite } from '@/lib/careShare';
import { roleTitles } from '@/lib/model';
import { usePatientLink } from '@/lib/patientLink';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

interface SharedDataItem {
  icon: IconName;
  title: string;
  detail?: string;
}

/** ما يصل إلى الشريك بعد الربط، بحسب مسارات `users/{uid}/care` و`location` و`health` في القواعد. */
const sharedItems: SharedDataItem[] = [
  { icon: 'medical-outline', title: 'جرعات اليوم وحالتها', detail: 'ما أُخذ وما تأخر، دون المرفقات أو التقارير.' },
  { icon: 'calendar-outline', title: 'المواعيد الطبية القادمة', detail: 'خلال الأسبوعين القادمين فقط.' },
  { icon: 'locate-outline', title: 'موقعه المباشر وتنبيهات النطاق الآمن', detail: 'إن فعّل المريض مشاركة موقعه من إعداداته.' },
  { icon: 'heart-outline', title: 'ملخص مؤشراته من الساعة', detail: 'النبض والأكسجين والنوم، إن فعّل المشاركة الصحية.' },
];

/** ما لا يُشارك أبداً؛ يبقى في لقطة المالك الخاصة. */
const privateItems: SharedDataItem[] = [
  { icon: 'document-text-outline', title: 'الملف الطبي الكامل والمرفقات' },
  { icon: 'people-outline', title: 'قائمة شركائه الآخرين وإعداداته' },
];

/**
 * صفحة المشاركة والتفويض (ShareAuthorizationWindow.swift): بعد التحقق من رمز الربط وقبل تسجيله،
 * تعرض ما سيُشارك وما يبقى خاصاً، وتتيح للشريك تحديد اسمه الظاهر وإظهار بريده، ثم موافقته الصريحة.
 * المعاملات: `code` (الرمز)، و`contactKey` اختياري لحذف الدعوة الموجّهة بعد القبول.
 */
export default function ShareAuthorizationScreen() {
  const colors = useColors();
  const { code, contactKey } = useLocalSearchParams<{ code?: string; contactKey?: string }>();
  const { account, snapshot } = useStore();
  const { link } = usePatientLink();
  const uid = account?.uid ?? null;
  const followerEmail = account?.email ?? null;
  const [invite, setInvite] = useState<ResolvedInvite | null>(null);
  const [resolveFailure, setResolveFailure] = useState<string | null>(null);
  const resolveError = !code ? 'لم يصل رمز دعوة.' : resolveFailure;
  const [displayName, setDisplayName] = useState(snapshot.profile?.name || account?.displayName || '');
  const [shareEmail, setShareEmail] = useState(false);
  const [hasAgreed, setAgreed] = useState(false);
  const [isLinking, setLinking] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!code) return;
    let cancelled = false;
    resolveInvite(code, uid)
      .then((resolved) => {
        if (!cancelled) setInvite(resolved);
      })
      .catch((e) => {
        if (!cancelled) setResolveFailure(errorMessage(e));
      });
    return () => {
      cancelled = true;
    };
  }, [code, uid]);

  const trimmedName = displayName.trim();
  const canConfirm = Boolean(invite) && hasAgreed && trimmedName.length > 0 && !isLinking;

  const confirm = async () => {
    if (!invite || !canConfirm) return;
    setLinking(true);
    setError(null);
    try {
      const patient = await linkInvite(invite, uid, trimmedName, shareEmail ? followerEmail : null);
      link(patient);
      if (contactKey) await deletePartnerInvite(contactKey);
      router.dismissAll();
      router.replace('/patient-location');
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setLinking(false);
    }
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScreenHeader
        title="مراجعة المشاركة"
        trailing={
          <Pressable accessibilityLabel="إلغاء طلب الربط" disabled={isLinking} onPress={() => (router.canGoBack() ? router.dismissAll() : router.replace('/caregivers'))} style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="close" size={24} color={colors.textSecondary} />
          </Pressable>
        }
      />
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: metrics.screenMargin, gap: 18, paddingBottom: 24 }}>
        {!invite ? (
          <Card style={{ alignItems: 'center', gap: 12, paddingVertical: 28 }}>
            {resolveError ? (
              <>
                <Ionicons name="alert-circle-outline" size={32} color={colors.alert} />
                <T size={14} color={colors.alert} center>
                  {resolveError}
                </T>
                <PrimaryButton title="تغيير الرمز" icon="chevron-forward" tint={colors.primary} height={44} onPress={() => router.back()} />
              </>
            ) : (
              <>
                <ActivityIndicator color={colors.success} />
                <T size={13} color={colors.textSecondary}>
                  جارٍ التحقق من الرمز…
                </T>
              </>
            )}
          </Card>
        ) : (
          <>
            <Card style={{ alignItems: 'center', gap: 14, padding: 20 }}>
              <View style={{ width: 88, height: 88, borderRadius: 44, backgroundColor: colors.success + '1F', alignItems: 'center', justifyContent: 'center' }}>
                <CaregiverAvatar initial={invite.patientName.slice(0, 1)} isActive size={68} />
              </View>
              <T weight="bold" size={20} center>
                {invite.patientName} يدعوك لمشاركة الرعاية
              </T>
              <T size={14} color={colors.textSecondary} center>
                راجع التفاصيل واختر ما توافق على مشاركته قبل ربط الحساب.
              </T>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 999, backgroundColor: colors.success + '1F' }}>
                <Ionicons name={roleIcons[invite.role]} size={16} color={colors.success} />
                <T weight="semibold" size={14} color={colors.success}>
                  {roleTitles[invite.role]}
                </T>
              </View>
              {invite.expiresAt && (
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <Ionicons name="time-outline" size={14} color={colors.textSecondary} />
                  <T size={13} color={colors.textSecondary}>
                    صالح لمرة واحدة حتى {new Date(invite.expiresAt).toLocaleString('ar', { weekday: 'long', hour: 'numeric', minute: '2-digit' })}
                  </T>
                </View>
              )}
            </Card>

            <AuthorizationList title="ما الذي سيُشارك معك" icon="shield-checkmark" tint={colors.success} items={sharedItems} />
            <AuthorizationList title="ما يبقى خاصاً بالمريض" icon="lock-closed" tint={colors.textSecondary} items={privateItems} />

            <View style={{ gap: 10 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                <Ionicons name="id-card-outline" size={16} color={colors.textPrimary} />
                <T weight="semibold" size={14}>
                  ما يراه {invite.patientName} عنك
                </T>
              </View>
              <View style={{ paddingHorizontal: 12, paddingVertical: 6, borderRadius: metrics.innerRadius, backgroundColor: colors.field, gap: 4 }}>
                <Field
                  icon="person"
                  placeholder="اسمك كما سيظهر للمريض"
                  value={displayName}
                  onChangeText={(value) => {
                    setDisplayName(value.slice(0, 80));
                    setError(null);
                  }}
                  autoCorrect={false}
                  style={{ fontFamily: undefined }}
                />
                {followerEmail ? (
                  <>
                    <Divider />
                    <ToggleRow title="إظهار بريدي للمريض" detail={followerEmail} value={shareEmail} onChange={setShareEmail} />
                    <T size={12} color={colors.textSecondary} style={{ paddingBottom: 8 }}>
                      اختياري؛ لن يظهر بريدك للمريض ما لم تفعّل هذا الخيار.
                    </T>
                  </>
                ) : null}
              </View>
              <T size={13} color={colors.textSecondary}>
                الصلاحية الممنوحة لك: {roleTitles[invite.role]}. يستطيع المريض إلغاء الربط في أي وقت.
              </T>
            </View>

            <Pressable
              accessibilityRole="checkbox"
              accessibilityState={{ checked: hasAgreed }}
              accessibilityLabel="الموافقة على شروط المشاركة"
              onPress={() => {
                setAgreed((v) => !v);
                setError(null);
              }}
              style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12, padding: 12, borderRadius: metrics.innerRadius, borderWidth: 1.5, borderColor: hasAgreed ? colors.success : colors.separator }}
            >
              <Ionicons name={hasAgreed ? 'checkbox' : 'square-outline'} size={24} color={hasAgreed ? colors.success : colors.textSecondary} />
              <T size={14} style={{ flex: 1 }}>
                أوافق على استخدام هذه البيانات لرعاية {invite.patientName} فقط، وعدم مشاركتها مع أي طرف آخر.
              </T>
            </Pressable>
          </>
        )}
      </ScrollView>

      {invite && (
        <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 12, paddingBottom: 12, gap: 8, backgroundColor: colors.background }}>
          <InlineError message={error} />
          <PrimaryButton title={isLinking ? 'جارٍ ربط الحساب…' : 'أوافق وأربط الحساب'} icon={isLinking ? 'hourglass-outline' : 'link-outline'} height={54} loading={isLinking} disabled={!canConfirm} onPress={confirm} />
          <T size={12} color={colors.textSecondary} center>
            لن يبدأ الربط أو عرض البيانات إلا بعد موافقتك.
          </T>
        </View>
      )}
    </KeyboardAvoidingView>
  );
}

function AuthorizationList({ title, icon, tint, items }: { title: string; icon: IconName; tint: string; items: SharedDataItem[] }) {
  const colors = useColors();
  return (
    <View style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name={icon} size={16} color={colors.textPrimary} />
        <T weight="semibold" size={14}>
          {title}
        </T>
      </View>
      <View style={{ paddingHorizontal: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
        {items.map((item, index) => (
          <View key={item.title}>
            <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 8 }}>
              <Ionicons name={item.icon} size={20} color={tint} style={{ width: 24, textAlign: 'center' }} />
              <View style={{ flex: 1, gap: 2 }}>
                <T size={14}>{item.title}</T>
                {item.detail ? (
                  <T size={13} color={colors.textSecondary}>
                    {item.detail}
                  </T>
                ) : null}
              </View>
            </View>
            {index < items.length - 1 && <View style={{ height: 1, backgroundColor: colors.separator }} />}
          </View>
        ))}
      </View>
    </View>
  );
}
