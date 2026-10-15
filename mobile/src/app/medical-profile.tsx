import { router } from 'expo-router';
import { ScrollView, Switch, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { conditionIcons, confirm, DailyRoutineCard, FormRow, HealthClusterCard, HospitalRecordsCard, ProfileAvatar } from '@/components/profile/ProfileForms';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, Ionicons, PrimaryButton, T } from '@/components/ui';
import { ageGroupTitles, ageYears, conditionTitles, standardRoutine, toArabicDigits, type ChronicCondition, type MedicalProfile } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** شاشة «ملفي الطبي»: عرض الهوية الصحية المحفوظة مع التعديل الفوري لبعض الحقول (MedicalProfileView في iOS). */
export default function MedicalProfileScreen() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { snapshot, account, saveProfile } = useStore();
  const fallbackName = account?.displayName ?? 'مستخدم جرعة';
  const profile: MedicalProfile = snapshot.profile ?? { name: fallbackName, ageGroup: 'from40To59', conditions: [] };
  const age = ageYears(profile);
  const ordered = (Object.keys(conditionTitles) as ChronicCondition[]).filter((c) => profile.conditions.includes(c));
  const notes = profile.healthNotes ?? '';
  const alzheimer = Boolean(profile.isAlzheimerModeEnabled);
  const caregiverPhone = profile.caregiverPhone ?? '';

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="ملفي الطبي" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 24 }} showsVerticalScrollIndicator={false}>
        <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
          <ProfileAvatar photoData={profile.photoData} size={72} />
          <View style={{ flex: 1, gap: 6 }}>
            <T weight="bold" size={19}>
              {profile.name || fallbackName}
            </T>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Ionicons name="gift-outline" size={15} color={colors.textSecondary} />
              <T size={14} color={colors.textSecondary}>
                {profile.birthDate && age !== null
                  ? `${new Date(profile.birthDate).toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })} • ${toArabicDigits(age)} سنة`
                  : ageGroupTitles[profile.ageGroup]}
              </T>
            </View>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Ionicons name="water" size={15} color={profile.bloodType ? colors.alert : colors.textSecondary} />
              <T size={14} color={profile.bloodType ? colors.alert : colors.textSecondary}>
                {profile.bloodType ? `فصيلة الدم ${profile.bloodType}` : 'فصيلة الدم غير محددة'}
              </T>
            </View>
          </View>
        </Card>

        <Card>
          <CardHeader title="الحالة الصحية" icon="heart" tint={colors.alert} />
          {ordered.length === 0 ? (
            <T size={13} color={colors.textSecondary} style={{ minHeight: 44 }}>
              لم تُسجَّل أمراض مزمنة.
            </T>
          ) : (
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, paddingVertical: 4 }}>
              {ordered.map((condition) => (
                <View key={condition} style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 12, height: 40, borderRadius: 20, backgroundColor: colors.alert + '1F' }}>
                  <Ionicons name={conditionIcons[condition]} size={14} color={colors.alert} />
                  <T size={14} weight="semibold" color={colors.alert}>
                    {conditionTitles[condition]}
                  </T>
                </View>
              ))}
            </View>
          )}
          <Divider />
          <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 6 }}>
            <Ionicons name="document-text-outline" size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
            <T size={15} color={notes ? colors.textPrimary : colors.textSecondary} style={{ flex: 1 }}>
              {notes || 'لا توجد ملاحظات صحية.'}
            </T>
          </View>
        </Card>

        <HospitalRecordsCard records={profile.hospitalRecords ?? []} onChange={(hospitalRecords) => saveProfile({ hospitalRecords })} />
        <DailyRoutineCard routine={profile.routine ?? standardRoutine} onChange={(routine) => saveProfile({ routine })} />
        <HealthClusterCard
          selectedID={profile.healthClusterID}
          highlightsAlzheimer={alzheimer || profile.conditions.includes('alzheimer') || profile.ageGroup === 'over60'}
          onSelect={(healthClusterID) => saveProfile({ healthClusterID })}
        />

        <Card>
          <CardHeader title="نمط الرعاية" icon="hand-left" tint={colors.tint} />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
            <Ionicons name="extension-puzzle" size={20} color={colors.success} style={{ width: 24, textAlign: 'center' }} />
            <View style={{ flex: 1, gap: 2 }}>
              <T size={15}>وضع رعاية الزهايمر</T>
              <T size={12} color={colors.textSecondary}>
                {alzheimer ? 'مفعّل: تظهر شاشة المريض المبسّطة' : 'واجهة بثلاثة عناصر كبيرة وربط بمقدم الرعاية'}
              </T>
            </View>
            <Switch
              value={alzheimer}
              onValueChange={(isOn) => {
                if (!isOn) {
                  saveProfile({ isAlzheimerModeEnabled: false });
                  return;
                }
                confirm(
                  'تفعيل وضع الزهايمر؟',
                  'ستتحول الواجهة فوراً إلى شاشة المريض المبسّطة. يمكن لمقدم الرعاية فتح التطبيق الكامل أو إيقاف الوضع من زر «لمقدم الرعاية».',
                  'تفعيل',
                  () => saveProfile({ isAlzheimerModeEnabled: true, prefersLightInterface: true })
                );
              }}
              trackColor={{ true: colors.success, false: colors.separator }}
              thumbColor="#fff"
            />
          </View>
          {alzheimer && (
            <>
              <Divider />
              <FormRow icon="call-outline" title="مقدم الرعاية">
                <T size={14} weight="semibold" color={caregiverPhone ? colors.textPrimary : colors.warning}>
                  {caregiverPhone || 'لم يُحدد، عدّل الملف لإضافته'}
                </T>
              </FormRow>
            </>
          )}
          <Divider />
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch, opacity: alzheimer ? 0.5 : 1 }}>
            <Ionicons name="sunny" size={20} color={colors.warning} style={{ width: 24, textAlign: 'center' }} />
            <T size={15} style={{ flex: 1 }}>
              واجهة فاتحة لكبار السن
            </T>
            <Switch value={alzheimer || Boolean(profile.prefersLightInterface)} disabled={alzheimer} onValueChange={(prefersLightInterface) => saveProfile({ prefersLightInterface })} trackColor={{ true: colors.warning, false: colors.separator }} thumbColor="#fff" />
          </View>
          {alzheimer && (
            <T size={13} color={colors.textSecondary}>
              وضع الزهايمر يستخدم الواجهة الفاتحة تلقائياً.
            </T>
          )}
        </Card>
      </ScrollView>
      <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 10, paddingBottom: insets.bottom + 10 }}>
        <PrimaryButton title="تعديل الملف الطبي" icon="pencil" height={54} style={{ borderRadius: 16 }} onPress={() => router.push('/profile-setup?edit=1')} />
      </View>
    </View>
  );
}
