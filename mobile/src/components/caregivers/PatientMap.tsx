import * as Linking from 'expo-linking';
import { Component, useEffect, useRef, type ReactNode } from 'react';
import { ActivityIndicator, Pressable, View } from 'react-native';
import MapView, { Circle, Marker, PROVIDER_GOOGLE } from 'react-native-maps';

import { Ionicons, T } from '@/components/ui';
import type { SharedLocation } from '@/lib/careShare';
import { canShowEmbeddedMap } from '@/lib/maps';
import { mapsLink } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/** يلتقط أي خطأ في MapView (مفتاح Google Maps مفقود مثلاً) ويعرض البديل النصي بدل تعطيل التطبيق. */
class MapErrorBoundary extends Component<{ fallback: ReactNode; children: ReactNode }, { failed: boolean }> {
  state = { failed: false };
  static getDerivedStateFromError() {
    return { failed: true };
  }
  componentDidCatch() {}
  render() {
    return this.state.failed ? this.props.fallback : this.props.children;
  }
}

/**
 * خريطة بموقع المريض ودائرة دقة؛ أحمر خارج النطاق وأخضر داخله (PatientMap في PatientLocationView.swift).
 * يعرض دائماً سطراً نصياً بالإحداثيات ورابط «فتح في خرائط Google» ليعمل حتى بلا مفتاح خرائط.
 */
export function PatientMap({ location, isSharingPaused, patientName }: { location: SharedLocation | null; isSharingPaused: boolean; patientName: string }) {
  const colors = useColors();
  const tint = location?.isOutsideSafeZone ? colors.alert : colors.success;
  const fallback = (
    <View style={{ height: 300, alignItems: 'center', justifyContent: 'center', gap: 8, padding: 20, backgroundColor: colors.field }}>
      <Ionicons name="map-outline" size={32} color={colors.textSecondary} />
      <T size={13} color={colors.textSecondary} center>
        الخريطة المدمجة غير متاحة في هذا الإصدار. استخدم الرابط أدناه لعرض الموقع في خرائط Google.
      </T>
    </View>
  );

  return (
    <View style={{ gap: 8 }}>
      <View style={{ height: 300, borderRadius: metrics.cardRadius, overflow: 'hidden', borderWidth: 1, borderColor: colors.cardBorder, backgroundColor: colors.field }}>
        {!canShowEmbeddedMap() ? fallback : <MapErrorBoundary fallback={fallback}>{<LiveMap location={location} tint={tint} />}</MapErrorBoundary>}
        {location === null && (
          <View pointerEvents="none" style={{ position: 'absolute', top: 0, bottom: 0, start: 0, end: 0, alignItems: 'center', justifyContent: 'center' }}>
            <View style={{ padding: 16, borderRadius: 14, backgroundColor: colors.card, alignItems: 'center', gap: 8 }}>
              {isSharingPaused ? (
                <>
                  <Ionicons name="location-outline" size={24} color={colors.textSecondary} />
                  <T weight="semibold" size={13}>
                    أوقف {patientName} مشاركة موقعه
                  </T>
                </>
              ) : (
                <>
                  <ActivityIndicator color={colors.success} />
                  <T size={13} color={colors.textSecondary}>
                    بانتظار أول موقع من هاتف المريض…
                  </T>
                </>
              )}
            </View>
          </View>
        )}
      </View>
      {location && (
        <Pressable onPress={() => Linking.openURL(mapsLink(location.point, `موقع ${patientName}`))} style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 4 }}>
          <Ionicons name="navigate-outline" size={14} color={colors.tint} />
          <T size={12} color={colors.textSecondary} style={{ flex: 1 }}>
            {location.point.latitude.toFixed(5)}، {location.point.longitude.toFixed(5)}
            {location.accuracy > 0 ? ` (±${Math.round(location.accuracy)} م)` : ''}
          </T>
          <T weight="semibold" size={12} color={colors.tint}>
            فتح في خرائط Google
          </T>
        </Pressable>
      )}
    </View>
  );
}

function LiveMap({ location, tint }: { location: SharedLocation | null; tint: string }) {
  const ref = useRef<MapView>(null);
  const hadLocation = useRef(false);
  useEffect(() => {
    if (!location) return;
    const isFirst = !hadLocation.current;
    hadLocation.current = true;
    if (isFirst || location.isOutsideSafeZone) {
      ref.current?.animateToRegion({ ...location.point, latitudeDelta: 0.008, longitudeDelta: 0.008 }, 400);
    }
  }, [location]);
  return (
    <MapView
      ref={ref}
      provider={PROVIDER_GOOGLE}
      style={{ flex: 1 }}
      initialRegion={{ latitude: location?.point.latitude ?? 24.7136, longitude: location?.point.longitude ?? 46.6753, latitudeDelta: location ? 0.008 : 0.3, longitudeDelta: location ? 0.008 : 0.3 }}
      showsCompass
    >
      {location && location.accuracy > 0 && <Circle center={location.point} radius={location.accuracy} fillColor={tint + '26'} strokeColor={tint + '80'} strokeWidth={1} />}
      {location && (
        <Marker coordinate={location.point} title={location.patientName} anchor={{ x: 0.5, y: 0.5 }}>
          <View style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: tint, borderWidth: 2, borderColor: '#fff', alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="walk" size={20} color="#fff" />
          </View>
        </Marker>
      )}
    </MapView>
  );
}
