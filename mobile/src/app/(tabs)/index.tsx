import { TAB_BAR_INSET } from './_layout';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Platform, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { AlzheimerHome } from '@/components/alzheimer/AlzheimerHome';
import { CampaignAnnouncementModal, CampaignBannerCard } from '@/components/home/CampaignCards';
import { HomeHeader } from '@/components/home/HomeHeader';
import { InsightsTeaserCard } from '@/components/insights/InsightsTeaserCard';
import { HydrationCard } from '@/components/home/HydrationCard';
import { DoseActionToast } from '@/components/home/DoseActionToast';
import { NextDoseCard, NoDoseNowCard } from '@/components/home/NextDoseCard';
import { TodayTimeline } from '@/components/home/TodayTimeline';
import { WeekStrip } from '@/components/home/WeekStrip';
import { Card, EmptyState, Ionicons, SecondaryButton, T } from '@/components/ui';
import { useAlzheimerMode } from '@/lib/alzheimerMode';
import { useActiveCampaign } from '@/lib/campaigns';
import { isDoseActionable, isSameDay } from '@/lib/model';
import { useStore, useToday } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/**
 * الشاشة الرئيسية (المتابعة اليومية): الترويسة، شريط الأسبوع (ثابتان)، ثم محتوى قابل للتمرير يضم
 * بطاقة المناسبة التوعوية، الجرعة التالية، شرب الماء، مساعد الرعاية، وجدول اليوم.
 * عند تفعيل وضع الزهايمر تُعرض شاشة المريض الميسّرة بدلاً من ذلك (في iOS يبدّل الجذر كله).
 */
export default function Home() {
  const isAlzheimerMode = useAlzheimerMode();
  const { saveProfile } = useStore();
  const [caregiverView, setCaregiverView] = useState(false);

  if (isAlzheimerMode && !caregiverView) {
    return <AlzheimerHome onOpenFullApp={() => setCaregiverView(true)} onDisableMode={() => saveProfile({ isAlzheimerModeEnabled: false })} />;
  }
  return <StandardHome showsReturnBanner={isAlzheimerMode} onReturnToPatient={() => setCaregiverView(false)} />;
}

function StandardHome({ showsReturnBanner, onReturnToPatient }: { showsReturnBanner: boolean; onReturnToPatient: () => void }) {
  const colors = useColors();
  const { snapshot, account, settings, owner, saveProfile } = useStore();
  const [selected, setSelected] = useState(() => new Date());
  const day = useToday(selected);
  const now = useNow();
  const isToday = isSameDay(selected, new Date(now));
  // تُبرز بطاقة الجرعة التالية فقط ما حان وقته؛ قبل ذلك تبقى الجرعات مطوية ويُكتفى بتنويه موجز.
  const nextDueNow = day.nextDue && isDoseActionable(day.nextDue, now) ? day.nextDue : null;
  const name = snapshot.profile?.name || account?.displayName || '';
  const campaignState = useActiveCampaign(owner, settings.awarenessCampaigns);
  const [announcementClosed, setAnnouncementClosed] = useState(false);

  const addCheckup = () => {
    campaignState.markAnnounced();
    setAnnouncementClosed(true);
    router.push('/add-appointment');
  };

  const confirmDisableAlzheimer = () => {
    const message = 'ستعود الواجهة إلى وضعها العادي بكل تفاصيلها. يمكن إعادة التفعيل من الإعدادات أو الملف الطبي.';
    if (Platform.OS === 'web') {
      if (window.confirm(message)) saveProfile({ isAlzheimerModeEnabled: false });
      return;
    }
    Alert.alert('إيقاف وضع الزهايمر؟', message, [
      { text: 'تراجع', style: 'cancel' },
      { text: 'إيقاف', style: 'destructive', onPress: () => saveProfile({ isAlzheimerModeEnabled: false }) },
    ]);
  };

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }} edges={['top']}>
      {showsReturnBanner && (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, height: 40, paddingHorizontal: metrics.screenMargin, backgroundColor: colors.success }}>
          <Ionicons name="people" size={16} color="#fff" />
          <T weight="semibold" size={13} color="#fff" style={{ flex: 1 }}>
            وضع مقدم الرعاية
          </T>
          <Pressable onPress={confirmDisableAlzheimer} accessibilityRole="button" style={{ height: 30, paddingHorizontal: 10, borderRadius: 15, backgroundColor: 'rgba(255,255,255,0.2)', justifyContent: 'center' }}>
            <T weight="bold" size={12} color="#fff">
              الوضع الكامل
            </T>
          </Pressable>
          <Pressable onPress={onReturnToPatient} accessibilityRole="button" style={{ height: 30, paddingHorizontal: 10, borderRadius: 15, backgroundColor: 'rgba(255,255,255,0.2)', flexDirection: 'row', alignItems: 'center', gap: 4 }}>
            <Ionicons name="return-down-back" size={14} color="#fff" />
            <T weight="bold" size={12} color="#fff">
              شاشة المريض
            </T>
          </Pressable>
        </View>
      )}

      <HomeHeader name={name} date={selected} takenCount={day.takenCount} totalDoses={day.doses.length} />
      <WeekStrip selected={selected} onSelect={setSelected} />

      <ScrollView showsVerticalScrollIndicator={false} contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 8, gap: metrics.cardSpacing, paddingBottom: TAB_BAR_INSET + 16 }}>
        {campaignState.campaign && campaignState.showsBanner && (
          <CampaignBannerCard campaign={campaignState.campaign} onAddCheckup={addCheckup} onDismiss={campaignState.dismiss} />
        )}

        {isToday && nextDueNow && <NextDoseCard item={nextDueNow} />}
        {isToday && !nextDueNow && day.doses.length > 0 && <NoDoseNowCard next={day.nextDue ?? null} />}

        {settings.waterReminders && <HydrationCard owner={owner} />}

        <InsightsTeaserCard />

        {day.doses.length === 0 && day.appointments.length === 0 ? (
          <Card>
            <EmptyState icon="calendar-clear-outline" title="لا شيء في هذا اليوم" detail="أضف دواءً بزر + ليظهر جدولك هنا مع التذكيرات." />
            <SecondaryButton title="إضافة فحص أو موعد" icon="calendar-outline" color={colors.appointment} onPress={() => router.push('/add-appointment')} />
          </Card>
        ) : (
          <TodayTimeline doses={day.doses} appointments={day.appointments} date={selected} />
        )}
      </ScrollView>

      <DoseActionToast bottom={TAB_BAR_INSET + 8} />

      {campaignState.campaign && (
        <CampaignAnnouncementModal
          campaign={campaignState.campaign}
          visible={campaignState.shouldAnnounce && !announcementClosed}
          onAddCheckup={addCheckup}
          onDismiss={() => {
            campaignState.markAnnounced();
            setAnnouncementClosed(true);
          }}
        />
      )}
    </SafeAreaView>
  );
}
