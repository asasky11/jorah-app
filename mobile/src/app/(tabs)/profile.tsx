import { router, type Href } from 'expo-router';
import { Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { confirm, ProfileAvatar } from '@/components/profile/ProfileForms';
import { Card, Divider, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { ageGroupTitles, toArabicDigits } from '@/lib/model';
import { useStore, type SyncStatus } from '@/lib/store';
import { metrics, useColors } from '@/theme';

import { TAB_BAR_INSET } from './_layout';

/** تبويب «ملفي»: بطاقة المستخدم وقائمة أقسام الملف والرعاية والإعدادات (ProfileHubView في iOS). */
export default function Profile() {
  const colors = useColors();
  const { snapshot, account, syncStatus, signOut } = useStore();
  const profile = snapshot.profile;
  const userName = profile?.name || account?.displayName || 'مستخدم جرعة';
  const caregivers = snapshot.caregivers;
  const activeCount = caregivers.filter((c) => c.status === 'active').length;

  const medicalSubtitle = (() => {
    if (!profile) return 'لم يُستكمل بعد';
    const count = profile.conditions.length;
    if (count === 0) return 'لا أمراض مزمنة مسجّلة';
    return `${toArabicDigits(count)} حالة مزمنة` + (profile.isAlzheimerModeEnabled ? ' • وضع الزهايمر مفعّل' : '');
  })();

  const confirmSignOut = () =>
    confirm('تسجيل الخروج؟', 'ستبقى بياناتك محفوظة على هذا الجهاز ويمكنك الدخول مجدداً في أي وقت.', 'تسجيل الخروج', () => signOut(), true);

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: TAB_BAR_INSET + 16 }} showsVerticalScrollIndicator={false}>
        <T weight="bold" size={24}>
          ملفي
        </T>

        <Card style={{ gap: 14 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
            <ProfileAvatar photoData={profile?.photoData} size={56} />
            <View style={{ flex: 1, gap: 4 }}>
              <T weight="bold" size={19}>
                {userName}
              </T>
              {!!account?.email && (
                <T size={12} color={colors.textSecondary} numberOfLines={1}>
                  {account.email}
                </T>
              )}
              <T size={13} color={colors.textSecondary}>
                {profile ? ageGroupTitles[profile.ageGroup] : 'مريض • الحساب الرئيسي'}
              </T>
            </View>
          </View>
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Pressable
              accessibilityRole="button"
              onPress={() => router.push('/medical-profile')}
              style={({ pressed }) => ({
                flex: 1,
                height: 44,
                borderRadius: metrics.innerRadius,
                borderWidth: 1,
                borderColor: colors.separator,
                backgroundColor: pressed ? colors.field : 'transparent',
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 6,
              })}
            >
              <Ionicons name="id-card-outline" size={18} color={colors.textPrimary} />
              <T weight="semibold" size={14}>
                استعراض بياناتي
              </T>
            </Pressable>
            <PrimaryButton title="تعديل بياناتي" icon="pencil" tint={colors.primary} height={44} style={{ flex: 1 }} onPress={() => router.push('/profile-setup?edit=1')} />
          </View>
        </Card>

        {account?.isGuest && (
          <Card style={{ gap: 10 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <Ionicons name="person-circle-outline" size={20} color={colors.warning} />
              <T weight="semibold" size={14} color={colors.warning}>
                أنت في وضع الضيف ببيانات تجريبية
              </T>
            </View>
            <T size={13} color={colors.textSecondary}>
              الجرعات والمواعيد والشركاء المعروضون أمثلة للاستكشاف. سجّل الدخول لتبدأ ببياناتك الحقيقية مع الحفظ السحابي ومشاركة الرعاية.
            </T>
            <PrimaryButton title="تسجيل الدخول أو إنشاء حساب" icon="key-outline" tint={colors.warning} height={44} onPress={() => signOut()} />
          </Card>
        )}

        <Card style={{ paddingVertical: 6, paddingHorizontal: 0 }}>
          <HubRow icon="people" title="شركاء الرعاية" subtitle={caregivers.length === 0 ? 'لم تتم إضافة أحد بعد' : `${toArabicDigits(activeCount)} نشط من ${toArabicDigits(caregivers.length)}`} tint={colors.success} href="/caregivers" />
          <RowDivider />
          <HubRow icon="location" title="موقعي الآن" subtitle="تحديد موقعك على الخريطة ومشاركته" tint={colors.primary} href="/my-location" />
          <RowDivider />
          <HubRow icon="walk" title="موقع المريض" subtitle="يصلك تلقائياً مع تنبيه عند الخروج من النطاق" tint={colors.appointment} href="/patient-location" />
          <RowDivider />
          <HubRow icon="shield-checkmark" title="النطاق الآمن" subtitle="تنبيه مقدم الرعاية عند الخروج من النطاق" tint={colors.success} href="/safe-zone" />
          <RowDivider />
          <HubRow icon="heart" title="ملفي الطبي" subtitle={medicalSubtitle} tint={colors.alert} href="/medical-profile" />
          <RowDivider />
          <HubRow icon="id-card" title="بطاقة التعريف الطبية" subtitle="الاسم والأمراض والأدوية ورقم الطوارئ، للمشاركة والطباعة" tint={colors.primary} href="/medical-id" />
          <RowDivider />
          <HubRow icon="document-text" title="تقرير الطبيب" subtitle="الأدوية والأعراض والقياسات الحيوية في ملف يقدَّم للطبيب" tint={colors.primary} href="/doctor-report" />
          <RowDivider />
          <HubRow icon="watch" title="صحتي والساعة الذكية" subtitle="نبض القلب، الأكسجين، النوم، تخطيط القلب" tint="#C2185B" href="/health" />
          <RowDivider />
          <HubRow icon="checkbox" title="التقييمات الصحية" subtitle="اختبار خطر ما قبل السكري بنقاط لكل إجابة" tint={colors.primary} href="/assessments" />
          <RowDivider />
          <HubRow icon="bulb" title="مساعد الرعاية الذكي" subtitle="أنماط سلوك المريض ونصائح لتحسين يومه" tint={colors.warning} href="/insights" />
          <RowDivider />
          <HubRow icon="settings" title="الإعدادات" subtitle="التنبيهات والمظهر والخصوصية" tint={colors.tint} href="/settings" />
        </Card>

        <Card>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 32 }}>
            <Ionicons name="sync-outline" size={20} color={colors.textSecondary} />
            <T style={{ flex: 1 }}>المزامنة</T>
            <T size={13} color={colors.textSecondary}>
              {syncText(syncStatus, Boolean(account?.isGuest))}
            </T>
          </View>
          {!account?.isGuest && (
            <T size={12} color={colors.textSecondary} style={{ marginTop: 8 }}>
              بياناتك هي نفسها في تطبيق جرعة على الآيفون: أي جرعة تؤكدها هنا تظهر هناك تلقائياً.
            </T>
          )}
        </Card>

        <Pressable accessibilityRole="button" onPress={confirmSignOut} style={({ pressed }) => ({ opacity: pressed ? 0.8 : 1 })}>
          <Card style={{ height: 52, padding: 0, borderRadius: metrics.innerRadius, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8 }}>
            <Ionicons name="log-out-outline" size={20} color={colors.alert} />
            <T weight="bold" size={16} color={colors.alert}>
              تسجيل الخروج
            </T>
          </Card>
        </Pressable>
      </ScrollView>
    </SafeAreaView>
  );
}

function RowDivider() {
  return (
    <View style={{ paddingHorizontal: 12 }}>
      <Divider />
    </View>
  );
}

/** صف قسم في قائمة الملف الشخصي. */
function HubRow({ icon, title, subtitle, tint, href }: { icon: IconName; title: string; subtitle: string; tint: string; href: Href }) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      onPress={() => router.push(href)}
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 12, minHeight: 60, opacity: pressed ? 0.7 : 1 })}
    >
      <View style={{ width: 40, height: 40, borderRadius: 12, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={20} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15}>
          {title}
        </T>
        <T size={12} color={colors.textSecondary} numberOfLines={1}>
          {subtitle}
        </T>
      </View>
      <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
    </Pressable>
  );
}

function syncText(status: SyncStatus, isGuest: boolean): string {
  if (isGuest) return 'محلية فقط';
  switch (status.kind) {
    case 'local':
      return 'غير متصلة';
    case 'syncing':
      return 'جارٍ المزامنة…';
    case 'synced':
      return `آخر مزامنة ${status.at.toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })}`;
    case 'failed':
      return 'تعذرت المزامنة';
  }
}
