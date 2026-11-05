import { useState } from 'react';
import { Image, Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

interface Page {
  icon?: IconName;
  tint: 'success' | 'appointment' | 'warning';
  title: string;
  subtitle: string;
  features: { icon: IconName; text: string }[];
}

/** نفس صفحات الترحيب في تطبيق iOS؛ الأولى تعرض شعار التطبيق. */
const pages: Page[] = [
  {
    tint: 'success',
    title: 'مرحباً بك في جرعة',
    subtitle: 'منظّم أدويتك ومواعيدك الطبية في مكان واحد، بتصميم هادئ وسهل.',
    features: [
      { icon: 'calendar-outline', text: 'تقويم يومي وأسبوعي لجرعاتك ومواعيدك' },
      { icon: 'checkmark-circle-outline', text: 'تأكيد التناول بلمسة واحدة' },
      { icon: 'shield-checkmark-outline', text: 'بياناتك الصحية محمية ولا تُشارك مع أحد' },
    ],
  },
  {
    icon: 'alarm',
    tint: 'appointment',
    title: 'تذكير دقيق في وقته',
    subtitle: 'إشعار عند كل جرعة مع زر «أخذت الدواء» أو «تأجيل» دون فتح التطبيق.',
    features: [
      { icon: 'notifications-outline', text: 'تنبيهات واضحة على شاشة القفل' },
      { icon: 'time-outline', text: 'تأجيل ١٥ دقيقة بلمسة' },
      { icon: 'cube-outline', text: 'متابعة المخزون المتبقي من كل دواء' },
    ],
  },
  {
    icon: 'people',
    tint: 'warning',
    title: 'رعاية مشتركة مع عائلتك',
    subtitle: 'حسابك نفسه يعمل على أندرويد والآيفون، وبياناتك تتزامن تلقائياً.',
    features: [
      { icon: 'cloud-done-outline', text: 'مزامنة سحابية آمنة' },
      { icon: 'phone-portrait-outline', text: 'سجّل الدخول من أي جهاز' },
      { icon: 'heart-outline', text: 'وضع ميسّر لكبار السن' },
    ],
  },
];

export default function Onboarding() {
  const colors = useColors();
  const { completeOnboarding } = useStore();
  const [index, setIndex] = useState(0);
  const page = pages[index];
  const tint = colors[page.tint];
  const isLast = index === pages.length - 1;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }}>
      <View style={{ height: metrics.minTouch, flexDirection: 'row', justifyContent: 'flex-end', paddingHorizontal: metrics.screenMargin }}>
        {!isLast && (
          <Pressable onPress={completeOnboarding} hitSlop={12} style={{ justifyContent: 'center' }}>
            <T weight="semibold" color={colors.textSecondary}>
              تخطي
            </T>
          </Pressable>
        )}
      </View>

      <ScrollView contentContainerStyle={{ flexGrow: 1, justifyContent: 'center', padding: 24, gap: 28 }}>
        <View style={{ alignItems: 'center' }}>
          {page.icon ? (
            <View
              style={{
                width: 136,
                height: 136,
                borderRadius: 68,
                backgroundColor: tint + '24',
                borderWidth: 1.5,
                borderColor: tint + '40',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Ionicons name={page.icon} size={56} color={tint} />
            </View>
          ) : (
            <View style={{ alignItems: 'center', gap: 12 }}>
              <Image source={require('../../assets/icon.png')} style={{ width: 136, height: 136, borderRadius: 30 }} accessibilityLabel="شعار جرعة" />
              <T weight="semibold" size={17} color={colors.textSecondary}>
                تجربة صحية رقمية
              </T>
            </View>
          )}
        </View>

        <View style={{ gap: 10 }}>
          <T weight="bold" size={26} center>
            {page.title}
          </T>
          <T size={15} color={colors.textSecondary} center>
            {page.subtitle}
          </T>
        </View>

        <View style={{ gap: 14 }}>
          {page.features.map((feature) => (
            <View key={feature.text} style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
              <View style={{ width: 34, height: 34, borderRadius: 17, backgroundColor: tint + '1F', alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name={feature.icon} size={17} color={tint} />
              </View>
              <T style={{ flex: 1 }}>{feature.text}</T>
            </View>
          ))}
        </View>
      </ScrollView>

      <View style={{ padding: metrics.screenMargin, gap: 16 }}>
        <View style={{ flexDirection: 'row', justifyContent: 'center', gap: 6 }}>
          {pages.map((_, i) => (
            <View key={i} style={{ width: i === index ? 22 : 8, height: 8, borderRadius: 4, backgroundColor: i === index ? colors.success : colors.separator }} />
          ))}
        </View>
        <PrimaryButton
          title={isLast ? 'ابدأ الآن' : 'التالي'}
          icon={isLast ? 'arrow-back-circle' : 'chevron-back'}
          onPress={() => (isLast ? completeOnboarding() : setIndex(index + 1))}
        />
      </View>
    </SafeAreaView>
  );
}
