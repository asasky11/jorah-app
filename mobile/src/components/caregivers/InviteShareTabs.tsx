import * as Clipboard from 'expo-clipboard';
import { useEffect, useState } from 'react';
import { View } from 'react-native';
import QRCode from 'react-native-qrcode-svg';

import { Chip, Ionicons, SecondaryButton, T } from '@/components/ui';
import { inviteExpiresAt, inviteLink, type InviteCode } from '@/lib/careShare';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** تبويبا QR والرابط السريع مع عدّاد تنازلي حي لصلاحية الرمز (InviteShareTabs في InviteWindow.swift). */
export function InviteShareTabs({ invite }: { invite: InviteCode }) {
  const colors = useColors();
  const [tab, setTab] = useState<'qr' | 'link'>('qr');
  const now = useNow(1000);
  const remaining = Math.max(0, inviteExpiresAt(invite) - now);
  const total = Math.ceil(remaining / 1000);
  const isExpired = remaining <= 0;
  const link = inviteLink(invite.code);
  const pad = (n: number) => String(n).padStart(2, '0');

  return (
    <View style={{ gap: 14, alignItems: 'center' }}>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <Chip title="رمز الاستجابة QR" icon="qr-code-outline" selected={tab === 'qr'} onPress={() => setTab('qr')} tint={colors.primary} />
        <Chip title="الرابط السريع" icon="link-outline" selected={tab === 'link'} onPress={() => setTab('link')} tint={colors.primary} />
      </View>

      {tab === 'qr' ? (
        <View accessibilityLabel="رمز QR للدعوة" style={{ width: 220, height: 220, borderRadius: 16, backgroundColor: '#fff', alignItems: 'center', justifyContent: 'center' }}>
          <QRCode value={link} size={196} backgroundColor="#fff" color="#0E3A5A" ecl="M" />
        </View>
      ) : (
        <View style={{ width: '100%', gap: 12, minHeight: 220, justifyContent: 'center' }}>
          <View style={{ padding: 14, borderRadius: metrics.innerRadius, backgroundColor: colors.field, direction: 'ltr' }}>
            <T weight="semibold" size={13} center numberOfLines={3} ellipsizeMode="middle" selectable>
              {link}
            </T>
          </View>
          <CopyLinkButton link={link} />
        </View>
      )}

      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name="hourglass-outline" size={15} color={isExpired ? colors.alert : colors.textSecondary} />
        <T weight="semibold" size={13} color={isExpired ? colors.alert : colors.textSecondary}>
          {isExpired ? 'انتهت صلاحية الرمز. أنشئ رمزاً جديداً.' : `تنتهي صلاحية الرمز خلال ${pad(Math.floor(total / 60))}:${pad(total % 60)}`}
        </T>
      </View>
    </View>
  );
}

/** زر نسخ الرابط مع تأكيد مرئي مؤقت. */
export function CopyLinkButton({ link }: { link: string }) {
  const colors = useColors();
  const [didCopy, setDidCopy] = useState(false);
  useEffect(() => {
    if (!didCopy) return;
    const timer = setTimeout(() => setDidCopy(false), 2500);
    return () => clearTimeout(timer);
  }, [didCopy]);
  return (
    <SecondaryButton
      title={didCopy ? 'تم نسخ الرابط' : 'نسخ الرابط'}
      icon={didCopy ? 'checkmark' : 'copy-outline'}
      color={didCopy ? colors.success : undefined}
      onPress={() => {
        Clipboard.setStringAsync(link).then(() => setDidCopy(true));
      }}
    />
  );
}
