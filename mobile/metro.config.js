const { getDefaultConfig } = require('expo/metro-config');
const path = require('path');

const config = getDefaultConfig(__dirname);

// Expo Go لا يحوي الوحدة الأصلية ExpoTopicSubscriptionModule (رسائل Push حسب الموضوع)،
// بينما expo-notifications يطلبها عند الاستيراد مباشرة، فينهار التطبيق قبل أن يبدأ.
// نوجّه الاستيراد إلى نسخة اختيارية لا تنهار إن غابت الوحدة. التذكيرات المحلية غير متأثرة.
const originalResolveRequest = config.resolver.resolveRequest;
config.resolver.resolveRequest = (context, moduleName, platform) => {
  if (platform === 'android' && /expo-notifications[\\/]build[\\/]TopicSubscriptionModule(\.android)?(\.js)?$/.test(moduleName)
      || (moduleName === './TopicSubscriptionModule' && context.originModulePath.includes(`expo-notifications${path.sep}build`))) {
    return { type: 'sourceFile', filePath: path.resolve(__dirname, 'src/shims/TopicSubscriptionModule.js') };
  }
  // react-native-maps مكتبة أصلية بلا دعم للويب؛ على المتصفح نوجّهها إلى بديل مبني على Google Maps JavaScript API.
  if (platform === 'web' && moduleName === 'react-native-maps') {
    return { type: 'sourceFile', filePath: path.resolve(__dirname, 'src/shims/react-native-maps.web.tsx') };
  }
  return originalResolveRequest
    ? originalResolveRequest(context, moduleName, platform)
    : context.resolveRequest(context, moduleName, platform);
};

module.exports = config;
