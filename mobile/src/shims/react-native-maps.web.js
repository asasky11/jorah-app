// بديل react-native-maps على الويب: المكتبة أصلية فقط، فنُعيد مكوّنات تعرض البديل النصي (MapErrorBoundary) بدل الانهيار.
function Unsupported() {
  throw new Error('react-native-maps is not available on web');
}
module.exports = {
  __esModule: true,
  default: Unsupported,
  Marker: Unsupported,
  Circle: Unsupported,
  Polyline: Unsupported,
  Polygon: Unsupported,
  PROVIDER_GOOGLE: 'google',
  PROVIDER_DEFAULT: null,
};
