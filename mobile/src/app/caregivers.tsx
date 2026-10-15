import { router } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { Alert, AppState, Pressable, ScrollView, Switch, View } from 'react-native';

import { PatientCareStatusCard } from '@/components/caregivers/PatientCareStatusCard';
import { CaregiverAvatar, CaregiverStatusChip, RowButton, StatusBanner, relationIcons, roleIcons } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { deletePartnerInvite, fetchPartnerInvite, isCareShareAvailable, removeFollower, useFollowerWatcher, type PartnerInvite } from '@/lib/careShare';
import { relationTitles, roleShortTitles, type Caregiver, type CaregiverRole } from '@/lib/model';
import { usePatientLink } from '@/lib/patientLink';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * شاشة شركاء الرعاية (CaregiverSyncView.swift): حالة الرعاية المشتركة، الدعوة برمز QR أو رابط،
 * مشاركة الموقع، متابعة مريض (جهة الشريك)، وقائمة الشركاء بحالتهم وصلاحياتهم.
 */
export default function CaregiversScreen() {
  const colors = useColors();
  const { snapshot, account, settings, updateSettings, removeCaregiver } = useStore();
  const { patient, unlink } = usePatientLink();
  const caregivers = snapshot.caregivers;
  const activeCount = caregivers.filter((c) => c.status === 'active').length;
  const uid = account?.uid ?? null;
  useFollowerWatcher();

  const showInvite = (role: CaregiverRole) => {
    if (!uid || !isCareShareAvailable) {
      Alert.alert('سجّل الدخول أولاً', 'لإنشاء رمز ربط يتعرف عليه تطبيق جرعة على هاتف قريبك، سجّل الدخول بحساب Google أو Apple أو البريد من شاشة «ملفي».', [{ text: 'حسناً' }]);
      return;
    }
    router.push({ pathname: '/invite', params: { role } });
  };

  const confirmRemove = (caregiver: Caregiver) => {
    Alert.alert('إزالة الشريك؟', 'لن يتمكن من متابعة جدولك أو تلقي تنبيهاتك بعد الآن.', [
      { text: 'تراجع', style: 'cancel' },
      {
        text: 'إزالة',
        style: 'destructive',
        onPress: () => {
          removeCaregiver(caregiver.id);
          if (uid && caregiver.followerUID) removeFollower(uid, caregiver.followerUID);
        },
      },
    ]);
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="شركاء الرعاية" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }}>
        <Card>
          <StatusBanner
            icon="people"
            tint={colors.success}
            title="الرعاية المشتركة"
            detail={caregivers.length === 0 ? 'اربط حسابك بقريب ليتابع جرعاتك ومواعيدك عن بُعد.' : `${activeCount} من ${caregivers.length} شركاء نشطون، والبيانات تتزامن فورياً.`}
          />
        </Card>

        <IncomingInviteCard />

        <Card>
          <CardHeader title="دعوة قريب" icon="link-outline" tint={colors.tint} />
          <T size={13} color={colors.textSecondary} style={{ marginBottom: 12 }}>
            يمسح قريبك رمز QR من تطبيق جرعة على هاتفه، أو ترسل له رابط الدعوة. الرمز صالح لعشر دقائق ولمرة واحدة.
          </T>
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <PrimaryButton title="رمز الربط" icon="qr-code-outline" height={48} style={{ flex: 1 }} onPress={() => showInvite('viewOnly')} />
            <SecondaryButton title="إضافة شخص" icon="person-add-outline" style={{ flex: 1 }} onPress={() => router.push('/add-partner')} />
          </View>
        </Card>

        <LocationSharingCard
          isEnabled={settings.shareLocationWithCaregivers}
          hasCloudAccount={Boolean(uid)}
          onToggle={(value) => updateSettings({ shareLocationWithCaregivers: value })}
        />

        <Card>
          <CardHeader title="متابعة مريض" icon="walk-outline" tint={colors.appointment} />
          {patient ? (
            <View style={{ gap: 12 }}>
              <RowButton onPress={() => router.push('/patient-location')}>
                <CaregiverAvatar initial={patient.name.slice(0, 1)} isActive />
                <View style={{ flex: 1, gap: 3 }}>
                  <T weight="semibold" size={14}>
                    موقع {patient.name}
                  </T>
                  <T size={12} color={colors.textSecondary}>
                    يصلك موقعه تلقائياً وتنبيه فوري عند خروجه من النطاق الآمن.
                  </T>
                </View>
              </RowButton>
              <Pressable
                accessibilityRole="button"
                onPress={() =>
                  Alert.alert('إلغاء الربط؟', `لن تصلك تحديثات موقع ${patient.name} بعد الآن. يمكنك الربط مجدداً برمز جديد.`, [
                    { text: 'تراجع', style: 'cancel' },
                    { text: 'إلغاء الربط', style: 'destructive', onPress: unlink },
                  ])
                }
                style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}
              >
                <T weight="semibold" size={13} color={colors.alert}>
                  إلغاء الربط بهذا المريض
                </T>
              </Pressable>
            </View>
          ) : (
            <>
              <T size={13} color={colors.textSecondary} style={{ marginBottom: 12 }}>
                هل أنت قريب أو مقدم رعاية؟ أدخل رمز الربط من هاتف المريض ليصلك موقعه تلقائياً.
              </T>
              <PrimaryButton title="الانضمام برمز الربط" icon="key-outline" tint={colors.appointment} height={48} onPress={() => router.push('/join-invite')} />
            </>
          )}
        </Card>

        {patient && <PatientCareStatusCard patient={patient} />}

        <Card>
          <CardHeader
            title="الشركاء"
            icon="person-circle-outline"
            tint={colors.appointment}
            trailing={
              caregivers.length ? (
                <View style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 999, backgroundColor: colors.appointment + '24' }}>
                  <T weight="bold" size={12} color={colors.appointment}>
                    {caregivers.length}
                  </T>
                </View>
              ) : undefined
            }
          />
          {caregivers.length === 0 ? (
            <View style={{ alignItems: 'center', paddingVertical: 20, gap: 8 }}>
              <Ionicons name="people-outline" size={28} color={colors.textSecondary} />
              <T weight="semibold" size={14}>
                لا يوجد شركاء بعد
              </T>
              <T size={13} color={colors.textSecondary} center>
                أنشئ رمز ربط أو أضف شخصاً لتبدأ الرعاية المشتركة.
              </T>
            </View>
          ) : (
            <View style={{ gap: 10 }}>
              {caregivers.map((caregiver) => (
                <PartnerRow key={caregiver.id} caregiver={caregiver} onPress={() => router.push({ pathname: '/add-partner', params: { id: caregiver.id } })} onLongPress={() => confirmRemove(caregiver)} />
              ))}
            </View>
          )}
        </Card>
      </ScrollView>
    </View>
  );
}

/** صف شريك واحد: صورة رمزية، الاسم والقرابة والصلاحية، وشارة الحالة. */
function PartnerRow({ caregiver, onPress, onLongPress }: { caregiver: Caregiver; onPress: () => void; onLongPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityHint="يفتح صلاحيات الشريك وتنبيهاته"
      onPress={onPress}
      onLongPress={onLongPress}
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.field, opacity: pressed ? 0.8 : 1 })}
    >
      <CaregiverAvatar initial={caregiver.name.trim().slice(0, 1)} isActive={caregiver.status === 'active'} />
      <View style={{ flex: 1, gap: 3 }}>
        <T weight="semibold" size={14} numberOfLines={1}>
          {caregiver.name}
        </T>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
          <Ionicons name={relationIcons[caregiver.relation] ?? 'person-outline'} size={12} color={colors.textSecondary} />
          <T size={12} color={colors.textSecondary}>
            {relationTitles[caregiver.relation] ?? 'أخرى'} •
          </T>
          <Ionicons name={roleIcons[caregiver.role] ?? 'eye-outline'} size={12} color={colors.textSecondary} />
          <T size={12} color={colors.textSecondary}>
            {roleShortTitles[caregiver.role] ?? 'متابعة'}
          </T>
        </View>
      </View>
      <CaregiverStatusChip status={caregiver.status} />
      <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
    </Pressable>
  );
}

/** بطاقة جهة المريض: حالة الإرسال التلقائي لموقعه إلى الشركاء المرتبطين. */
function LocationSharingCard({ isEnabled, hasCloudAccount, onToggle }: { isEnabled: boolean; hasCloudAccount: boolean; onToggle: (value: boolean) => void }) {
  const colors = useColors();
  const state = !isEnabled
    ? { title: 'متوقفة', detail: 'لا يصل موقعك لأي شريك، ويرى شركاؤك أنك أوقفت المشاركة.', tint: colors.textSecondary, icon: 'location-outline' as const }
    : !isCareShareAvailable
      ? { title: 'غير متاحة', detail: 'المشاركة السحابية غير متاحة حالياً على هذا الجهاز.', tint: colors.warning, icon: 'location-outline' as const }
      : !hasCloudAccount
        ? { title: 'تتطلب حساباً', detail: 'سجّل الدخول بحساب Google أو Apple أو البريد ليصل موقعك إلى شركائك.', tint: colors.warning, icon: 'location-outline' as const }
        : { title: 'تعمل تلقائياً', detail: 'يصل موقعك إلى كل شريك ربط حسابه برمزك، وفوراً عند الخروج من النطاق الآمن.', tint: colors.success, icon: 'radio-outline' as const };
  return (
    <Card>
      <CardHeader title="مشاركة موقعي" icon="locate-outline" tint={colors.success} />
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: metrics.minTouch }}>
        <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: state.tint, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={state.icon} size={18} color="#fff" />
        </View>
        <View style={{ flex: 1, gap: 3 }}>
          <T weight="semibold" size={14}>
            {state.title}
          </T>
          <T size={12} color={colors.textSecondary}>
            {state.detail}
          </T>
        </View>
        <Switch
          value={isEnabled}
          trackColor={{ true: colors.success, false: colors.separator }}
          thumbColor="#fff"
          onValueChange={(value) => {
            if (value) {
              onToggle(true);
              return;
            }
            Alert.alert('إيقاف مشاركة الموقع؟', 'سيُحذف آخر موقع أرسلته، ولن يصل موقعك ولا تنبيهات خروجك من النطاق الآمن إلى شركائك عبر التطبيق حتى تعيد التفعيل.', [
              { text: 'تراجع', style: 'cancel' },
              { text: 'إيقاف', style: 'destructive', onPress: () => onToggle(false) },
            ]);
          }}
        />
      </View>
    </Card>
  );
}

/** دعوة موجّهة إلى بريد الحساب الحالي («X يدعوك لمشاركة الرعاية»)، كما في checkIncomingInvite في ContentView. */
function IncomingInviteCard() {
  const colors = useColors();
  const { account } = useStore();
  const { patient } = usePatientLink();
  const [invite, setInvite] = useState<PartnerInvite | null>(null);
  const [dismissed, setDismissed] = useState<string | null>(null);
  const email = account?.email ?? null;
  const uid = account?.uid ?? null;

  const check = useCallback(async () => {
    if (!email || !uid) return;
    setInvite(await fetchPartnerInvite(email));
  }, [email, uid]);

  useEffect(() => {
    const timer = setTimeout(check, 0);
    const subscription = AppState.addEventListener('change', (state) => {
      if (state === 'active') check();
    });
    return () => {
      clearTimeout(timer);
      subscription.remove();
    };
  }, [check]);

  if (!invite || patient?.uid === invite.patientUID || dismissed === `${invite.contactKey}|${invite.code}`) return null;
  return (
    <Card style={{ borderColor: colors.success + '80' }}>
      <StatusBanner icon="mail-unread-outline" tint={colors.success} title={`${invite.patientName} يدعوك لمشاركة الرعاية`} detail={`${invite.relation ? `بوصفك ${invite.relation}. ` : ''}راجع ما سيُشارك معك ووافق قبل الربط.`} />
      <View style={{ flexDirection: 'row', gap: 10, marginTop: 12 }}>
        <PrimaryButton title="مراجعة الدعوة" icon="shield-checkmark-outline" height={44} style={{ flex: 1 }} onPress={() => router.push({ pathname: '/share-authorization', params: { code: invite.code, contactKey: invite.contactKey } })} />
        <SecondaryButton
          title="لاحقاً"
          height={44}
          onPress={() => setDismissed(`${invite.contactKey}|${invite.code}`)}
        />
        <SecondaryButton
          title="رفض"
          height={44}
          color={colors.alert}
          onPress={() => {
            deletePartnerInvite(invite.contactKey);
            setInvite(null);
          }}
        />
      </View>
    </Card>
  );
}
