import { Tabs } from 'expo-router';
import { Pressable, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { AddButton } from '@/components/AddButton';
import { Ionicons, T, type IconName } from '@/components/ui';
import { metrics, useColors } from '@/theme';

/** التبويبات الأربعة كما في MainTabView في iOS: الرئيسية، التقويم، (+)، الأدوية، ملفي. */
const tabs: { name: string; title: string; icon: IconName; activeIcon: IconName }[] = [
  { name: 'index', title: 'الرئيسية', icon: 'home-outline', activeIcon: 'home' },
  { name: 'calendar', title: 'التقويم', icon: 'calendar-outline', activeIcon: 'calendar' },
  { name: 'medications', title: 'الأدوية', icon: 'medkit-outline', activeIcon: 'medkit' },
  { name: 'profile', title: 'ملفي', icon: 'person-outline', activeIcon: 'person' },
];

/** ارتفاع الشريط العائم مع الزر المرتفع، لتحجز الشاشات مساحته أسفل قوائمها. */
export const TAB_BAR_INSET = 64 + 22 + 6 + 12;

type TabBarProps = {
  state: { index: number; routes: { key: string; name: string }[] };
  navigation: {
    emit: (event: { type: 'tabPress'; target: string; canPreventDefault: true }) => { defaultPrevented: boolean };
    navigate: (name: string) => void;
  };
};

function FloatingTabBar({ state, navigation }: TabBarProps) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const renderTab = (tab: (typeof tabs)[number]) => {
    const index = state.routes.findIndex((route: { name: string }) => route.name === tab.name);
    const focused = state.index === index;
    return (
      <Pressable
        key={tab.name}
        onPress={() => {
          const event = navigation.emit({ type: 'tabPress', target: state.routes[index].key, canPreventDefault: true });
          if (!focused && !event.defaultPrevented) navigation.navigate(tab.name);
        }}
        accessibilityRole="button"
        accessibilityState={{ selected: focused }}
        accessibilityLabel={tab.title}
        style={{ flex: 1, height: 64, alignItems: 'center', justifyContent: 'center', gap: 2 }}
      >
        <Ionicons name={focused ? tab.activeIcon : tab.icon} size={22} color={focused ? colors.success : colors.textSecondary} />
        <T size={11} weight={focused ? 'semibold' : 'regular'} color={focused ? colors.success : colors.textSecondary}>{tab.title}</T>
        <View style={{ width: 4, height: 4, borderRadius: 2, backgroundColor: focused ? colors.success : 'transparent' }} />
      </Pressable>
    );
  };
  return (
    <View pointerEvents="box-none" style={{ position: 'absolute', bottom: 0, left: 0, right: 0, paddingBottom: insets.bottom + 6, paddingHorizontal: metrics.screenMargin }}>
      <View style={{ alignItems: 'center' }}>
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            height: 64,
            width: '100%',
            marginTop: 22,
            paddingHorizontal: 6,
            borderRadius: 28,
            backgroundColor: colors.card,
            borderWidth: 1,
            borderColor: colors.cardBorder,
            shadowColor: '#000',
            shadowOpacity: 0.12,
            shadowRadius: 14,
            shadowOffset: { width: 0, height: 6 },
            elevation: 8,
          }}
        >
          {tabs.slice(0, 2).map(renderTab)}
          <View style={{ width: 74 }} />
          {tabs.slice(2).map(renderTab)}
        </View>
        <View style={{ position: 'absolute', top: 0, alignItems: 'center' }}>
          <AddButton inline />
        </View>
      </View>
    </View>
  );
}

export default function TabsLayout() {
  const colors = useColors();
  return (
    <Tabs tabBar={(props) => <FloatingTabBar state={props.state} navigation={props.navigation as unknown as TabBarProps['navigation']} />} screenOptions={{ headerShown: false, sceneStyle: { backgroundColor: colors.background } }}>
      {tabs.map((tab) => (
        <Tabs.Screen key={tab.name} name={tab.name} options={{ title: tab.title }} />
      ))}
    </Tabs>
  );
}
