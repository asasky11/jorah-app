import { useMemo, useState } from 'react';
import { ActivityIndicator, Pressable, View } from 'react-native';

import { Ionicons, T, type IconName } from '@/components/ui';
import { captureImageText, isTextRecognitionAvailable, type ImageSource, type ImageTextResult } from '@/lib/textRecognition';
import { metrics, useColors } from '@/theme';

/**
 * زرّا «تصوير» و«من الصور» اللذان يقرآن النص من الصورة على الجهاز ويعيدانه للشاشة
 * (نظير SmallAction + PhotosPicker في iOS). يختفيان في البناءات التي لا تتوفر فيها القراءة (الويب، Expo Go).
 */
export function ImageTextButtons({
  cameraTitle = 'تصوير',
  libraryTitle = 'من الصور',
  busyText = 'جارٍ قراءة النص من الصورة…',
  tint,
  disabled,
  onText,
  onFailure,
}: {
  cameraTitle?: string;
  libraryTitle?: string;
  busyText?: string;
  tint?: string;
  disabled?: boolean;
  onText: (text: string) => void;
  /** يُستدعى عند رفض الإذن أو تعذّر قراءة أي نص؛ الإلغاء لا يُبلَّغ. */
  onFailure: (reason: Exclude<ImageTextResult['kind'], 'text' | 'cancelled'>) => void;
}) {
  const colors = useColors();
  const [busy, setBusy] = useState(false);
  const available = useMemo(() => isTextRecognitionAvailable(), []);
  if (!available) return null;

  const run = async (source: ImageSource) => {
    setBusy(true);
    try {
      const result = await captureImageText(source);
      if (result.kind === 'text') onText(result.text);
      else if (result.kind !== 'cancelled') onFailure(result.kind);
    } finally {
      setBusy(false);
    }
  };

  const color = tint ?? colors.tint;
  return (
    <View style={{ gap: 8 }}>
      <View style={{ flexDirection: 'row', gap: 12 }}>
        <SmallAction title={cameraTitle} icon="camera" tint={color} disabled={busy || disabled} onPress={() => run('camera')} />
        <SmallAction title={libraryTitle} icon="images" tint={color} disabled={busy || disabled} onPress={() => run('library')} />
      </View>
      {busy ? (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 32 }}>
          <ActivityIndicator color={color} />
          <T size={13} color={colors.textSecondary}>{busyText}</T>
        </View>
      ) : null}
    </View>
  );
}

/** رسالة عربية جاهزة لسبب الفشل، تعرضها الشاشات في تنبيه أو سطر حالة. */
export function imageTextFailureMessage(reason: 'denied' | 'unreadable', unreadable: string): string {
  return reason === 'denied' ? 'لم يُمنح إذن الكاميرا. فعّله من إعدادات الجهاز ثم حاول مجدداً.' : unreadable;
}

function SmallAction({ title, icon, tint, disabled, onPress }: { title: string; icon: IconName; tint: string; disabled?: boolean; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={title}
      style={({ pressed }) => ({
        flex: 1,
        minHeight: metrics.minTouch,
        borderRadius: metrics.innerRadius,
        backgroundColor: colors.field,
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'center',
        gap: 8,
        paddingHorizontal: 10,
        opacity: disabled ? 0.5 : pressed ? 0.8 : 1,
      })}
    >
      <Ionicons name={icon} size={18} color={tint} />
      <T size={14} weight="semibold" color={tint} numberOfLines={1} style={{ flexShrink: 1 }}>{title}</T>
    </Pressable>
  );
}
