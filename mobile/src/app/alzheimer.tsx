import { router } from 'expo-router';

import { AlzheimerHome } from '@/components/alzheimer/AlzheimerHome';
import { useStore } from '@/lib/store';

/** شاشة وضع رعاية الزهايمر الميسّر كمسار مستقل (/alzheimer)؛ الشاشة الرئيسية تعرض المحتوى نفسه عند تفعيل الوضع. */
export default function AlzheimerScreen() {
  const { saveProfile } = useStore();
  const goHome = () => (router.canGoBack() ? router.back() : router.replace('/'));
  return (
    <AlzheimerHome
      onOpenFullApp={goHome}
      onDisableMode={() => {
        saveProfile({ isAlzheimerModeEnabled: false });
        goHome();
      }}
    />
  );
}
