import * as Linking from 'expo-linking';
import { Modal, Pressable, ScrollView, View } from 'react-native';

import { Ionicons, PrimaryButton, T } from '@/components/ui';
import type { AwarenessCampaign } from '@/lib/campaigns';
import { metrics, useColors } from '@/theme';

/**
 * بطاقة المناسبة التوعوية أعلى الشاشة الرئيسية (CampaignBannerCard): خلفية بلون الحملة، رمزها،
 * العنوان والرسالة القصيرة، وزران «اعرف المزيد» و«أضف موعد فحص»، مع زر إخفاء يذكّر النظام ألا يعيدها هذه السنة.
 */
export function CampaignBannerCard({ campaign, onAddCheckup, onDismiss }: { campaign: AwarenessCampaign; onAddCheckup: () => void; onDismiss: () => void }) {
  return (
    <View
      style={{
        borderRadius: metrics.cardRadius,
        padding: metrics.cardPadding,
        gap: 12,
        backgroundColor: campaign.accent,
        overflow: 'hidden',
        shadowColor: campaign.accent,
        shadowOpacity: 0.3,
        shadowRadius: 12,
        shadowOffset: { width: 0, height: 6 },
        elevation: 4,
      }}
    >
      <View pointerEvents="none" style={{ position: 'absolute', bottom: -30, start: -20, opacity: 0.1 }}>
        <Ionicons name={campaign.icon} size={120} color="#fff" />
      </View>
      <View pointerEvents="none" style={{ position: 'absolute', top: 0, end: 0, width: '55%', height: '100%', backgroundColor: campaign.secondary, opacity: 0.35 }} />

      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
        <View style={{ width: 48, height: 48, borderRadius: 24, backgroundColor: 'rgba(255,255,255,0.22)', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={campaign.icon} size={24} color="#fff" />
        </View>
        <View style={{ flex: 1, gap: 4 }}>
          <T weight="bold" size={16} color="#fff">
            {campaign.title}
          </T>
          <T size={14} color="#fff">
            {campaign.headline}
          </T>
        </View>
        <Pressable onPress={onDismiss} accessibilityLabel="إخفاء بطاقة المناسبة" style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: 'rgba(255,255,255,0.18)', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="close" size={16} color="#fff" />
        </Pressable>
      </View>

      <View style={{ flexDirection: 'row', gap: 10 }}>
        {campaign.learnMoreURL && (
          <Pressable
            onPress={() => Linking.openURL(campaign.learnMoreURL ?? '')}
            accessibilityRole="button"
            style={({ pressed }) => ({ flex: 1, height: 40, borderRadius: 20, backgroundColor: 'rgba(255,255,255,0.2)', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, opacity: pressed ? 0.8 : 1 })}
          >
            <Ionicons name="information-circle-outline" size={16} color="#fff" />
            <T weight="semibold" size={14} color="#fff">
              اعرف المزيد
            </T>
          </Pressable>
        )}
        {campaign.suggestedCheckup && (
          <Pressable
            onPress={onAddCheckup}
            accessibilityRole="button"
            style={({ pressed }) => ({ flex: 1, height: 40, borderRadius: 20, backgroundColor: '#fff', flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, paddingHorizontal: 8, opacity: pressed ? 0.85 : 1 })}
          >
            <Ionicons name="calendar" size={16} color={campaign.accent} />
            <T weight="semibold" size={13} color={campaign.accent} numberOfLines={1}>
              {campaign.suggestedCheckup}
            </T>
          </Pressable>
        )}
      </View>
    </View>
  );
}

/** نافذة الإعلان الوسطية التي تظهر مرة واحدة في بداية كل مناسبة (CampaignAnnouncementWindow). */
export function CampaignAnnouncementModal({ campaign, visible, onAddCheckup, onDismiss }: { campaign: AwarenessCampaign; visible: boolean; onAddCheckup: () => void; onDismiss: () => void }) {
  const colors = useColors();
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onDismiss}>
      <Pressable onPress={onDismiss} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.5)', justifyContent: 'center', padding: metrics.screenMargin }}>
        <Pressable onPress={() => {}} style={{ borderRadius: metrics.cardRadius, overflow: 'hidden', backgroundColor: colors.card, maxHeight: '88%' }}>
          <ScrollView bounces={false}>
            <View style={{ backgroundColor: campaign.accent, alignItems: 'center', gap: 10, paddingVertical: 28, paddingHorizontal: 20 }}>
              <View pointerEvents="none" style={{ position: 'absolute', top: 0, end: 0, width: '50%', height: '100%', backgroundColor: campaign.secondary, opacity: 0.35 }} />
              <View style={{ width: 104, height: 104, borderRadius: 52, backgroundColor: 'rgba(255,255,255,0.2)', alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name={campaign.icon} size={56} color="#fff" />
              </View>
              <T weight="bold" size={22} color="#fff" center>
                {campaign.title}
              </T>
              <T size={14} color="rgba(255,255,255,0.9)" center>
                {campaign.headline}
              </T>
              <Pressable onPress={onDismiss} accessibilityLabel="إغلاق" style={{ position: 'absolute', top: 12, end: 12, width: 32, height: 32, borderRadius: 16, backgroundColor: 'rgba(255,255,255,0.2)', alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="close" size={16} color="#fff" />
              </Pressable>
            </View>

            <View style={{ padding: metrics.screenMargin, gap: 14 }}>
              <T size={15}>{campaign.message}</T>
              <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: campaign.accent + '1A' }}>
                <Ionicons name="bulb" size={18} color={campaign.accent} />
                <T size={14} weight="semibold" style={{ flex: 1 }}>
                  {campaign.tip}
                </T>
              </View>
              {campaign.suggestedCheckup && <PrimaryButton title={`أضف موعد ${campaign.suggestedCheckup}`} icon="calendar" tint={campaign.accent} onPress={onAddCheckup} />}
              {campaign.learnMoreURL && (
                <Pressable onPress={() => Linking.openURL(campaign.learnMoreURL ?? '')} accessibilityRole="button" style={{ minHeight: metrics.minTouch, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 }}>
                  <Ionicons name="open-outline" size={16} color={campaign.accent} />
                  <T weight="semibold" size={14} color={campaign.accent}>
                    اعرف المزيد من المصدر الرسمي
                  </T>
                </Pressable>
              )}
            </View>
          </ScrollView>
        </Pressable>
      </Pressable>
    </Modal>
  );
}
