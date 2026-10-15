import { requireOptionalNativeModule } from 'expo-modules-core';

// بديل آمن: يعيد كائناً فارغاً في Expo Go حيث لا توجد الوحدة الأصلية.
export default requireOptionalNativeModule('ExpoTopicSubscriptionModule') ?? {};
