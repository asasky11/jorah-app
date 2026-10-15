import { View } from 'react-native';

import { Ionicons, T, type IconName } from '@/components/ui';
import { metrics, useColors } from '@/theme';

/** نص زمني نسبي بالعربية (منذ دقائق / ساعات / أيام). */
export function relativeTime(iso: string, now = new Date()): string {
  const diff = Math.max(0, now.getTime() - new Date(iso).getTime());
  const minutes = Math.round(diff / 60000);
  if (minutes < 1) return 'الآن';
  if (minutes < 60) return `منذ ${minutes} دقيقة`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return `منذ ${hours} ساعة`;
  const days = Math.round(hours / 24);
  if (days < 30) return `منذ ${days} يوم`;
  return new Date(iso).toLocaleDateString('ar', { day: 'numeric', month: 'long' });
}

/** القيمة الرئيسية الكبيرة في أعلى البطاقة مع وحدتها وتاريخها. */
export function HeroValue({ value, unit, date, tint }: { value: string; unit: string; date?: string | null; tint: string }) {
  const colors = useColors();
  return (
    <View accessible style={{ flexDirection: 'row', alignItems: 'baseline', gap: 8, minHeight: metrics.minTouch }}>
      <T weight="bold" size={40} color={tint} style={{ lineHeight: 48 }}>
        {value}
      </T>
      <T weight="semibold" size={15} color={colors.textSecondary} style={{ flex: 1 }}>
        {unit}
      </T>
      {date && (
        <T size={12} color={colors.textSecondary}>
          {relativeTime(date)}
        </T>
      )}
    </View>
  );
}

/** صف قياس: أيقونة وعنوان، ثم القيمة والوحدة والتاريخ على الجهة الأخرى. */
export function MetricRow({ icon, title, value, unit, date, iconTint }: { icon: IconName; title: string; value?: string | null; unit?: string | null; date?: string | null; iconTint?: string }) {
  const colors = useColors();
  return (
    <View accessible style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={18} color={iconTint ?? colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T size={15} style={{ flex: 1 }}>
        {title}
      </T>
      <View style={{ alignItems: 'flex-end', gap: 2 }}>
        {value ? (
          <>
            <View style={{ flexDirection: 'row', alignItems: 'baseline', gap: 4 }}>
              <T weight="bold" size={14}>
                {value}
              </T>
              {unit && (
                <T size={12} color={colors.textSecondary}>
                  {unit}
                </T>
              )}
            </View>
            {date && (
              <T size={11} color={colors.textSecondary}>
                {relativeTime(date)}
              </T>
            )}
          </>
        ) : (
          <T size={14} color={colors.textSecondary}>
            —
          </T>
        )}
      </View>
    </View>
  );
}

/** نص الحالة الفارغة داخل البطاقة. */
export function NoReadingText({ message = 'لا توجد قراءة بعد. بيانات الساعة الذكية ستظهر هنا عند دعم Health Connect.' }: { message?: string }) {
  const colors = useColors();
  return (
    <T size={13} color={colors.textSecondary} style={{ minHeight: 44 }}>
      {message}
    </T>
  );
}
