import Ionicons from '@expo/vector-icons/Ionicons';
import { Tabs } from 'expo-router';

import { fonts, useColors } from '@/theme';

/** التبويبات: الرئيسية، الأدوية، ملفي (تبدأ من اليمين في الواجهة العربية). */
export default function TabsLayout() {
  const colors = useColors();
  return (
    <Tabs
      screenOptions={{
        headerShown: false,
        tabBarActiveTintColor: colors.success,
        tabBarInactiveTintColor: colors.textSecondary,
        tabBarStyle: { backgroundColor: colors.card, borderTopColor: colors.separator, height: 64, paddingTop: 6 },
        tabBarLabelStyle: { fontFamily: fonts.semibold, fontSize: 11 },
        sceneStyle: { backgroundColor: colors.background },
      }}
    >
      <Tabs.Screen
        name="index"
        options={{ title: 'الرئيسية', tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? 'home' : 'home-outline'} size={23} color={color} /> }}
      />
      <Tabs.Screen
        name="medications"
        options={{ title: 'الأدوية', tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? 'medkit' : 'medkit-outline'} size={23} color={color} /> }}
      />
      <Tabs.Screen
        name="profile"
        options={{ title: 'ملفي', tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? 'person' : 'person-outline'} size={23} color={color} /> }}
      />
    </Tabs>
  );
}
