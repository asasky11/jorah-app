import { Component, useEffect, useRef, type ReactNode } from 'react';
import { ActivityIndicator, Linking, Platform, Pressable, View } from 'react-native';
import MapView, { Circle, Marker, PROVIDER_GOOGLE, type MapPressEvent, type Region } from 'react-native-maps';

import { Ionicons, T } from '@/components/ui';
import { canShowEmbeddedMap } from '@/lib/maps';
import { formatDistance } from '@/lib/safeZone';
import { distanceMeters, mapsLink, type GeoPoint } from '@/lib/model';
import { metrics, useColors } from '@/theme';

/**
 * خريطة (Google) مع بديل نصي دائم: مفتاح الخرائط قد يكون غائباً في هذا البناء، فلا نعتمد عليها أبداً.
 * أي خطأ في عرض الخريطة يُلتقط ولا يُسقط التطبيق؛ وتحت الخريطة شريط بالإحداثيات وزر «فتح في خرائط Google».
 */
export interface MapOrFallbackProps {
  height?: number;
  /** مركز الكاميرا؛ null يعني بانتظار الموقع. */
  center: GeoPoint | null;
  /** عرض المنطقة المرئية بالأمتار. */
  spanMeters?: number;
  home?: GeoPoint | null;
  radius?: number;
  exitRadius?: number;
  isOutside?: boolean;
  user?: GeoPoint | null;
  accuracy?: number | null;
  onPress?: (point: GeoPoint) => void;
  /** تلميح يُعرض تحت الخريطة. */
  hint?: string;
  loadingText?: string;
}

export function regionFor(center: GeoPoint, spanMeters: number): Region {
  const latitudeDelta = spanMeters / 111_000;
  const longitudeDelta = latitudeDelta / Math.max(Math.cos((center.latitude * Math.PI) / 180), 0.1);
  return { latitude: center.latitude, longitude: center.longitude, latitudeDelta, longitudeDelta };
}

class MapErrorBoundary extends Component<{ fallback: ReactNode; children: ReactNode }, { failed: boolean }> {
  state = { failed: false };
  static getDerivedStateFromError() {
    return { failed: true };
  }
  componentDidCatch(error: unknown) {
    console.warn('تعذر عرض الخريطة:', error);
  }
  render() {
    return this.state.failed ? this.props.fallback : this.props.children;
  }
}

export function MapOrFallback(props: MapOrFallbackProps) {
  const colors = useColors();
  const { height = 300, center, hint } = props;
  const point = props.user ?? props.home ?? center;
  const fallback = <TextualFallback {...props} height={height} />;
  return (
    <View style={{ gap: 8 }}>
      {!canShowEmbeddedMap() || !center ? (
        fallback
      ) : (
        <MapErrorBoundary fallback={fallback}>
          <NativeMap {...props} center={center} height={height} />
        </MapErrorBoundary>
      )}
      {point ? <CoordinatesStrip point={point} home={props.home ?? null} /> : null}
      {hint ? (
        <View style={{ flexDirection: 'row', gap: 6, alignItems: 'flex-start' }}>
          <Ionicons name="hand-left-outline" size={14} color={colors.textSecondary} style={{ marginTop: 3 }} />
          <T size={12} color={colors.textSecondary} style={{ flex: 1 }}>
            {hint}
          </T>
        </View>
      ) : null}
    </View>
  );
}

function NativeMap({ center, spanMeters = 1200, home, radius, exitRadius, isOutside, user, accuracy, onPress, height }: MapOrFallbackProps & { center: GeoPoint; height: number }) {
  const colors = useColors();
  const ref = useRef<MapView>(null);
  const zoneColor = isOutside ? colors.alert : colors.success;

  const { latitude, longitude } = center;
  useEffect(() => {
    ref.current?.animateToRegion(regionFor({ latitude, longitude }, spanMeters), 400);
  }, [latitude, longitude, spanMeters]);

  return (
    <View style={{ height, borderRadius: metrics.cardRadius, overflow: 'hidden', borderWidth: 1, borderColor: colors.cardBorder }}>
      <MapView
        ref={ref}
        provider={Platform.OS === 'android' ? PROVIDER_GOOGLE : undefined}
        style={{ flex: 1 }}
        initialRegion={regionFor(center, spanMeters)}
        showsUserLocation
        showsMyLocationButton
        showsCompass
        onPress={onPress ? (event: MapPressEvent) => onPress(event.nativeEvent.coordinate) : undefined}
      >
        {home && exitRadius ? <Circle center={home} radius={exitRadius} strokeColor={colors.alert + 'B3'} strokeWidth={1.5} lineDashPattern={[6, 5]} fillColor="transparent" /> : null}
        {home && radius ? <Circle center={home} radius={radius} strokeColor={zoneColor} strokeWidth={2} fillColor={zoneColor + '2E'} /> : null}
        {home ? (
          <Marker coordinate={home} title="المنزل" anchor={{ x: 0.5, y: 0.5 }}>
            <View style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: colors.success, borderWidth: 2, borderColor: '#fff', alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="home" size={18} color="#fff" />
            </View>
          </Marker>
        ) : null}
        {user && accuracy && accuracy > 0 ? <Circle center={user} radius={accuracy} strokeColor={colors.tint + '66'} strokeWidth={1} fillColor={colors.tint + '1F'} /> : null}
      </MapView>
    </View>
  );
}

function TextualFallback({ center, home, user, accuracy, isOutside, height, loadingText, onPress }: MapOrFallbackProps & { height: number }) {
  const colors = useColors();
  const point = user ?? center;
  return (
    <View
      style={{
        minHeight: Math.min(height, 180),
        borderRadius: metrics.cardRadius,
        borderWidth: 1,
        borderColor: colors.cardBorder,
        backgroundColor: colors.field,
        alignItems: 'center',
        justifyContent: 'center',
        padding: metrics.cardPadding,
        gap: 8,
      }}
    >
      {!point ? (
        <>
          <ActivityIndicator color={colors.tint} />
          <T size={13} color={colors.textSecondary} center>
            {loadingText ?? 'جارٍ تحديد موقعك…'}
          </T>
        </>
      ) : (
        <>
          <Ionicons name="map-outline" size={30} color={colors.textSecondary} />
          <T weight="semibold" center>
            الخريطة غير متاحة على هذا الجهاز
          </T>
          <T size={13} color={colors.textSecondary} center>
            {`الإحداثيات: ${point.latitude.toFixed(5)}، ${point.longitude.toFixed(5)}`}
            {accuracy && accuracy > 0 ? `\nالدقة: ±${formatDistance(accuracy)}` : ''}
            {home && user ? `\nالمسافة عن المنزل: ${formatDistance(distanceMeters(user, home))}${isOutside ? ' (خارج النطاق)' : ''}` : ''}
          </T>
          {onPress && user ? (
            <Pressable onPress={() => onPress(user)} style={{ minHeight: metrics.minTouch, justifyContent: 'center' }}>
              <T weight="semibold" size={14} color={colors.tint}>
                استخدام موقعي الحالي كمركز
              </T>
            </Pressable>
          ) : null}
        </>
      )}
    </View>
  );
}

/** شريط دائم تحت الخريطة: الإحداثيات ورابط خرائط Google، يعمل حتى بلا مفتاح خرائط. */
function CoordinatesStrip({ point, home }: { point: GeoPoint; home: GeoPoint | null }) {
  const colors = useColors();
  const distance = home && (home.latitude !== point.latitude || home.longitude !== point.longitude) ? distanceMeters(point, home) : null;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
      <T size={12} color={colors.textSecondary} style={{ flex: 1 }} numberOfLines={2}>
        {`${point.latitude.toFixed(5)}، ${point.longitude.toFixed(5)}`}
        {distance !== null ? ` • ${formatDistance(distance)} عن المنزل` : ''}
      </T>
      <Pressable
        accessibilityRole="link"
        onPress={() => Linking.openURL(mapsLink(point, 'الموقع')).catch(() => undefined)}
        style={{ flexDirection: 'row', alignItems: 'center', gap: 4, minHeight: 36 }}
      >
        <Ionicons name="open-outline" size={14} color={colors.tint} />
        <T weight="semibold" size={12} color={colors.tint}>
          فتح في خرائط Google
        </T>
      </Pressable>
    </View>
  );
}
