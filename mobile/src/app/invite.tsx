import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import { ActivityIndicator, Alert, Pressable, ScrollView, Share, View } from 'react-native';

import { InviteShareTabs } from '@/components/caregivers/InviteShareTabs';
import { InlineError, roleIcons } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Ionicons, PrimaryButton, T } from '@/components/ui';
import { currentOrNewInvite, errorMessage, inviteLink, registerInvite, type InviteCode } from '@/lib/careShare';
import { roleShortTitles, roleTitles, type CaregiverRole } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * نافذة مشاركة الحساب والربط (ShareAndLinkWindow في InviteWindow.swift): رمز QR أو رابط سريع،
 * صلاحية الشريك، إرسال الرابط، وحالة الانتظار. يُسجَّل الرمز سحابياً قبل عرضه.
 */
export default function InviteScreen() {
  const colors = useColors();
  const params = useLocalSearchParams<{ role?: string }>();
  const { snapshot, account } = useStore();
  const uid = account?.uid ?? null;
  const patientName = snapshot.profile?.name || account?.displayName || '';
  const [role, setRole] = useState<CaregiverRole>(params.role === 'editor' ? 'editor' : 'viewOnly');
  const [attempt, setAttempt] = useState(0);

  const [registered, setRegistered] = useState<{ invite: InviteCode | null; error: string | null; key: string }>({ invite: null, error: null, key: '' });
  const key = `${role}|${uid ?? ''}|${attempt}`;

  useEffect(() => {
    if (!uid) return;
    const next = currentOrNewInvite(role);
    let cancelled = false;
    registerInvite(next, uid, patientName)
      .then(() => {
        if (!cancelled) setRegistered({ invite: next, error: null, key });
      })
      .catch((e) => {
        if (!cancelled) setRegistered({ invite: null, error: errorMessage(e), key });
      });
    return () => {
      cancelled = true;
    };
  }, [role, uid, patientName, attempt, key]);

  // نتيجة التسجيل تخص المفتاح الحالي فقط؛ وإلا نعرض التحميل.
  const invite = registered.key === key ? registered.invite : null;
  const error = !uid ? 'سجّل الدخول بحساب سحابي لإنشاء رمز ربط.' : registered.key === key ? registered.error : null;

  const shareMessage = invite ? `انضم لمتابعة رعاية ${patientName} في تطبيق جرعة.\nالصلاحية: ${roleTitles[invite.role]}.\nالرابط صالح لعشر دقائق ولمرة واحدة:\n${inviteLink(invite.code)}` : '';

  const chooseRole = () => {
    Alert.alert('صلاحية الشريك', undefined, [
      { text: roleTitles.viewOnly, onPress: () => setRole('viewOnly') },
      { text: roleTitles.editor, onPress: () => setRole('editor') },
      { text: 'إلغاء', style: 'cancel' },
    ]);
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="مشاركة الحساب والربط" backIcon="close" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: 18, paddingBottom: 32 }}>
        <View style={{ gap: 6 }}>
          <T weight="bold" size={20} center>
            اربط حسابك مع شريك الرعاية
          </T>
          <T size={13} color={colors.textSecondary} center>
            امسح الرمز أو شارك الرابط لربط حساب شريك الرعاية فوراً ومزامنة الجرعات والمواعيد.
          </T>
        </View>

        {invite ? (
          <InviteShareTabs invite={invite} />
        ) : error ? (
          <View style={{ padding: 20, gap: 12 }}>
            <InlineError message={error} />
            {uid && <PrimaryButton title="إعادة المحاولة" icon="refresh" onPress={() => setAttempt((n) => n + 1)} />}
          </View>
        ) : (
          <View style={{ height: 260, alignItems: 'center', justifyContent: 'center', gap: 10 }}>
            <ActivityIndicator color={colors.success} />
            <T size={13} color={colors.textSecondary}>
              جارٍ تجهيز رمز الربط…
            </T>
          </View>
        )}

        <Pressable accessibilityRole="button" onPress={chooseRole} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, height: 64, paddingHorizontal: 14, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
          <Ionicons name={roleIcons[role]} size={20} color={colors.textSecondary} />
          <T weight="semibold" size={14} style={{ flex: 1 }}>
            صلاحية الشريك: {roleShortTitles[role]}
          </T>
          <Ionicons name="chevron-expand-outline" size={16} color={colors.textSecondary} />
        </Pressable>

        <PrimaryButton title="إرسال رابط دعوة" icon="paper-plane" height={54} disabled={!invite} onPress={() => Share.share({ message: shareMessage })} />

        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 }}>
          <Ionicons name="hourglass-outline" size={15} color={colors.textSecondary} />
          <T size={13} color={colors.textSecondary}>
            في انتظار مسح الرمز أو قبول الدعوة…
          </T>
        </View>

        <Pressable onPress={() => router.back()} style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
          <T size={14} color={colors.textSecondary}>
            إغلاق
          </T>
        </Pressable>
      </ScrollView>
    </View>
  );
}
