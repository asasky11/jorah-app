import { Alert, Image, Platform, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Card, CardHeader, Divider, Ionicons, SecondaryButton, T, type IconName } from '@/components/ui';
import { ageGroupTitles, conditionTitles } from '@/lib/model';
import { useStore, type SyncStatus } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** تبويب «ملفي»: بطاقة المستخدم، الملف الطبي، حالة المزامنة، وتسجيل الخروج. */
export default function Profile() {
  const colors = useColors();
  const { snapshot, account, syncStatus, signOut } = useStore();
  const profile = snapshot.profile;
  // صورة الملف كما حفظها تطبيق iOS (Data بترميز Base64).
  const photo = typeof profile?.photoData === 'string' && profile.photoData.length > 0 ? `data:image/jpeg;base64,${profile.photoData}` : null;

  const confirmSignOut = () => {
    const message = account?.isGuest ? 'بيانات الضيف تبقى على هذا الجهاز.' : 'بياناتك محفوظة في حسابك وتعود عند الدخول مجدداً.';
    if (Platform.OS === 'web') {
      if (window.confirm(message)) signOut();
      return;
    }
    Alert.alert('تسجيل الخروج؟', message, [
      { text: 'تراجع', style: 'cancel' },
      { text: 'خروج', style: 'destructive', onPress: signOut },
    ]);
  };

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }}>
        <T weight="bold" size={24}>
          ملفي
        </T>

        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          {photo ? (
            <Image source={{ uri: photo }} style={{ width: 60, height: 60, borderRadius: 30 }} />
          ) : (
            <View style={{ width: 60, height: 60, borderRadius: 30, backgroundColor: colors.tint + '22', alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="person" size={28} color={colors.tint} />
            </View>
          )}
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="bold" size={19}>
              {profile?.name || account?.displayName}
            </T>
            {!!account?.email && (
              <T size={13} color={colors.textSecondary} numberOfLines={1}>
                {account.email}
              </T>
            )}
            <T size={13} color={colors.textSecondary}>
              {profile ? ageGroupTitles[profile.ageGroup] : ''}
            </T>
          </View>
        </Card>

        <Card>
          <CardHeader title="الأمراض المزمنة" icon="medkit" tint={colors.alert} />
          {profile?.conditions?.length ? (
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {profile.conditions.map((condition) => (
                <View key={condition} style={{ paddingHorizontal: 12, height: 32, borderRadius: 16, backgroundColor: colors.alert + '1A', justifyContent: 'center' }}>
                  <T size={13} weight="semibold" color={colors.alert}>
                    {conditionTitles[condition] ?? condition}
                  </T>
                </View>
              ))}
            </View>
          ) : (
            <T color={colors.textSecondary}>لا توجد أمراض مزمنة مسجّلة.</T>
          )}
        </Card>

        <Card>
          <CardHeader title="الحساب والمزامنة" icon="cloud" tint={colors.appointment} />
          <InfoRow icon={account?.isGuest ? 'person-circle-outline' : 'mail-outline'} title="طريقة الدخول" value={account?.isGuest ? 'ضيف (على هذا الجهاز فقط)' : 'البريد الإلكتروني'} />
          <Divider />
          <InfoRow icon="sync-outline" title="المزامنة" value={syncText(syncStatus, Boolean(account?.isGuest))} />
          {!account?.isGuest && (
            <T size={12} color={colors.textSecondary} style={{ marginTop: 8 }}>
              بياناتك هي نفسها في تطبيق جرعة على الآيفون: أي جرعة تؤكدها هنا تظهر هناك تلقائياً.
            </T>
          )}
        </Card>

        <SecondaryButton title="تسجيل الخروج" icon="log-out-outline" color={colors.alert} onPress={confirmSignOut} />
      </ScrollView>
    </SafeAreaView>
  );
}

function InfoRow({ icon, title, value }: { icon: IconName; title: string; value: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 32 }}>
      <Ionicons name={icon} size={20} color={colors.textSecondary} />
      <T style={{ flex: 1 }}>{title}</T>
      <T size={13} color={colors.textSecondary} style={{ flexShrink: 1 }}>
        {value}
      </T>
    </View>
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
