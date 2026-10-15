import type { ConfigContext, ExpoConfig } from 'expo/config';

/** يكمّل app.json بالقيم السرية من البيئة (مفتاح خرائط Google لأندرويد). */
export default ({ config }: ConfigContext): ExpoConfig => ({
  ...(config as ExpoConfig),
  android: {
    ...config.android,
    config: {
      ...config.android?.config,
      googleMaps: { apiKey: process.env.GOOGLE_MAPS_API_KEY ?? '' },
    },
  },
});
