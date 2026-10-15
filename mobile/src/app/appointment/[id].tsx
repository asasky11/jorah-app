import * as Clipboard from 'expo-clipboard';
import * as Linking from 'expo-linking';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Pressable, ScrollView, Share, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { openDirections } from '@/components/appointments/AppointmentRow';
import { AttachmentsSection } from '@/components/appointments/AttachmentsSection';
import { FormRow, PickerSheet } from '@/components/appointments/DateTimeRows';
import { leadTimeOptions, leadTimeSeconds, leadTimeTitles, matchingLeadTime } from '@/components/appointments/leadTime';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Divider, EmptyState, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { formatTime, hospitalRecordSummary, isSameDay, type ReminderItem } from '@/lib/model';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/** شاشة تفاصيل الموعد: الطبيب والعيادة، الملف الطبي، الموقع والتوجيه، التعليمات والتنبيه، المرفقات، وشريط الإجراءات. */
export default function AppointmentDetailsScreen() {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const { id } = useLocalSearchParams<{ id: string }>();
  const { snapshot, removeItem, setReminderLeadTime } = useStore();
  const item = snapshot.items.find((candidate) => candidate.id === id);
  const record = item?.hospitalRecordID ? snapshot.profile?.hospitalRecords?.find((r) => r.id === item.hospitalRecordID) : undefined;
  const [pickingLeadTime, setPickingLeadTime] = useState(false);

  const shareText = (appointment: ReminderItem) => {
    const time = new Date(appointment.time);
    const lines = [`📅 موعد: ${appointment.title}`];
    if (appointment.detail) lines.push(`👨‍⚕️ ${appointment.detail}`);
    lines.push(`🕒 ${time.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })} ${formatTime(time)}`);
    if (record) lines.push(`🗂️ ${hospitalRecordSummary(record)}`);
    if (appointment.location) lines.push(`📍 ${appointment.location}`);
    if (appointment.notes) lines.push(`📝 ${appointment.notes}`);
    lines.push('— من تطبيق جرعة');
    return lines.join('\n');
  };
  const share = () => item && Share.share({ message: shareText(item) });

  const confirmCancel = () =>
    Alert.alert('إلغاء الموعد؟', 'سيُحذف الموعد ومرفقاته من جدولك ولن تصلك تنبيهاته.', [
      { text: 'تراجع', style: 'cancel' },
      {
        text: 'إلغاء الموعد',
        style: 'destructive',
        onPress: () => {
          if (id) removeItem(id);
          if (router.canGoBack()) router.back();
          else router.replace('/');
        },
      },
    ]);

  if (!item) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.background }}>
        <ScreenHeader title="تفاصيل الموعد" />
        <View style={{ flex: 1, justifyContent: 'center' }}>
          <EmptyState icon="calendar-clear-outline" title="تم إلغاء هذا الموعد" detail="لم يُعثر على الموعد في جدولك." />
        </View>
      </View>
    );
  }

  const phone = phoneNumber(item.notes);
  const leadTime = matchingLeadTime(item.reminderLeadTime);

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader
        title="تفاصيل الموعد"
        trailing={
          <Pressable onPress={share} accessibilityLabel="مشاركة تفاصيل الموعد" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="share-social-outline" size={22} color={colors.textPrimary} />
          </Pressable>
        }
      />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 120 }} showsVerticalScrollIndicator={false}>
        <HeroCard item={item} />

        {record && (
          <Card>
            <CardHeader title="الملف الطبي" icon="folder-open-outline" tint={colors.appointment} />
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <Ionicons name="business-outline" size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
              <View style={{ flex: 1, gap: 2 }}>
                <T weight="semibold">{record.hospitalName}</T>
                {!!record.fileNumber && (
                  <T weight="bold" size={18} color={colors.appointment}>
                    رقم الملف: {record.fileNumber}
                  </T>
                )}
                {!!record.notes && (
                  <T size={12} color={colors.textSecondary}>
                    {record.notes}
                  </T>
                )}
              </View>
              {!!record.fileNumber && <CopyButton value={record.fileNumber} />}
            </View>
          </Card>
        )}

        {!!item.location && (
          <Card>
            <CardHeader title="الموقع" icon="location-outline" tint={colors.success} />
            <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 6 }}>
              <Ionicons name="business-outline" size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
              <T style={{ flex: 1 }}>{item.location}</T>
            </View>
            <PrimaryButton title="بدء التوجيه" icon="navigate" tint={colors.success} height={48} onPress={() => openDirections(item.location!)} style={{ marginTop: 10 }} />
            <View style={{ flexDirection: 'row', gap: 10, marginTop: 10 }}>
              <Pressable onPress={() => openDirections(item.location!)} accessibilityRole="button" style={{ flex: 1, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, minHeight: metrics.minTouch }}>
                <Ionicons name="map-outline" size={16} color={colors.success} />
                <T weight="semibold" size={13} color={colors.success}>
                  فتح في الخرائط
                </T>
              </Pressable>
              {phone && (
                <Pressable onPress={() => Linking.openURL(`tel:${phone}`)} accessibilityRole="button" style={{ flex: 1, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, minHeight: metrics.minTouch }}>
                  <Ionicons name="call-outline" size={16} color={colors.appointment} />
                  <T weight="semibold" size={13} color={colors.appointment}>
                    اتصال
                  </T>
                </Pressable>
              )}
            </View>
          </Card>
        )}

        <Card>
          <CardHeader title="التعليمات والتنبيه" icon="checkmark-done-outline" tint={colors.warning} />
          <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 6 }}>
            <Ionicons name="document-text-outline" size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
            <T style={{ flex: 1 }} color={item.notes ? colors.textPrimary : colors.textSecondary}>
              {item.notes || 'لا توجد تعليمات لهذا الموعد'}
            </T>
          </View>
          {phone && !item.location && (
            <Pressable onPress={() => Linking.openURL(`tel:${phone}`)} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
              <Ionicons name="call-outline" size={18} color={colors.appointment} />
              <T weight="semibold" size={14} color={colors.appointment}>
                اتصال
              </T>
            </Pressable>
          )}
          <Divider />
          <FormRow icon="notifications-outline" title="تنبيه قبل الموعد" onPress={() => setPickingLeadTime(true)}>
            <T weight="semibold" size={14} color={colors.warning}>
              {leadTimeTitles[leadTime]}
            </T>
            <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
          </FormRow>
        </Card>

        <AttachmentsSection itemId={item.id} />
      </ScrollView>

      {/* شريط الإجراءات السفلي */}
      <View style={{ position: 'absolute', start: metrics.screenMargin, end: metrics.screenMargin, bottom: insets.bottom + 8 }}>
        <Card style={{ flexDirection: 'row', padding: 8, borderRadius: 24 }}>
          <ActionBarButton icon="pencil" title="تعديل" tint={colors.tint} onPress={() => router.push({ pathname: '/add-appointment', params: { id: item.id } })} />
          <ActionBarButton icon="notifications" title="تنبيه" tint={colors.warning} onPress={() => setPickingLeadTime(true)} />
          <ActionBarButton icon="share-social-outline" title="مشاركة" tint={colors.success} onPress={share} />
          <ActionBarButton icon="trash-outline" title="إلغاء" tint={colors.alert} onPress={confirmCancel} />
        </Card>
      </View>

      <PickerSheet visible={pickingLeadTime} title="تنبيه قبل الموعد" onClose={() => setPickingLeadTime(false)}>
        {leadTimeOptions.map((option) => {
          const selected = option === leadTime;
          return (
            <Pressable
              key={option}
              onPress={() => {
                setReminderLeadTime(item.id, leadTimeSeconds(option));
                setPickingLeadTime(false);
              }}
              accessibilityRole="button"
              accessibilityState={{ selected }}
              style={{ flexDirection: 'row', alignItems: 'center', gap: 10, height: 50, paddingHorizontal: 14, borderRadius: metrics.innerRadius, backgroundColor: selected ? colors.success + '1F' : colors.field }}
            >
              <Ionicons name={selected ? 'checkmark-circle' : 'ellipse-outline'} size={20} color={selected ? colors.success : colors.textSecondary} />
              <T weight={selected ? 'semibold' : 'regular'}>{leadTimeTitles[option]}</T>
            </Pressable>
          );
        })}
      </PickerSheet>
    </View>
  );
}

/** البطاقة العلوية: نوع الموعد، الطبيب، حالة الموعد، كبسولات اليوم والوقت، والعد التنازلي. */
function HeroCard({ item }: { item: ReminderItem }) {
  const colors = useColors();
  const now = useNow();
  const time = new Date(item.time);
  const state = time.getTime() < now ? { title: 'منتهي', tint: colors.textSecondary } : isSameDay(time, new Date(now)) ? { title: 'اليوم', tint: colors.warning } : { title: 'قادم', tint: colors.success };
  return (
    <Card style={{ gap: 14 }}>
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
        <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: colors.appointment, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="medkit" size={24} color="#fff" />
        </View>
        <View style={{ flex: 1, gap: 2 }}>
          <T weight="bold" size={20}>
            {item.title}
          </T>
          {!!item.detail && (
            <T size={13} color={colors.textSecondary}>
              {item.detail}
            </T>
          )}
        </View>
        <View style={{ paddingHorizontal: 10, paddingVertical: 5, borderRadius: 12, backgroundColor: state.tint + '24' }}>
          <T weight="bold" size={12} color={state.tint}>
            {state.title}
          </T>
        </View>
      </View>
      <View style={{ flexDirection: 'row', gap: 10, flexWrap: 'wrap' }}>
        <InfoCapsule icon="calendar-outline" text={time.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' })} />
        <InfoCapsule icon="time-outline" text={formatTime(time)} />
      </View>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name={time.getTime() > now ? 'hourglass-outline' : 'checkmark-circle-outline'} size={15} color={colors.textSecondary} />
        <T size={13} color={colors.textSecondary}>
          {time.getTime() > now ? `يبدأ ${countdown(time.getTime() - now)} من الآن` : 'انتهى وقت هذا الموعد'}
        </T>
      </View>
    </Card>
  );
}

function InfoCapsule({ icon, text }: { icon: IconName; text: string }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 12, paddingVertical: 8, borderRadius: 18, backgroundColor: colors.field }}>
      <Ionicons name={icon} size={14} color={colors.appointment} />
      <T weight="semibold" size={14} numberOfLines={1}>
        {text}
      </T>
    </View>
  );
}

function CopyButton({ value }: { value: string }) {
  const colors = useColors();
  const [copied, setCopied] = useState(false);
  useEffect(() => {
    if (!copied) return;
    const timer = setTimeout(() => setCopied(false), 2000);
    return () => clearTimeout(timer);
  }, [copied]);
  return (
    <Pressable
      onPress={async () => {
        await Clipboard.setStringAsync(value);
        setCopied(true);
      }}
      accessibilityLabel={copied ? 'تم نسخ رقم الملف' : 'نسخ رقم الملف'}
      style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}
    >
      <Ionicons name={copied ? 'checkmark-circle' : 'copy-outline'} size={22} color={copied ? colors.success : colors.textSecondary} />
    </Pressable>
  );
}

function ActionBarButton({ icon, title, tint, onPress }: { icon: IconName; title: string; tint: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={{ flex: 1, height: 56, alignItems: 'center', justifyContent: 'center', gap: 4 }}>
      <Ionicons name={icon} size={20} color={tint} />
      <T size={11} weight="semibold">
        {title}
      </T>
    </Pressable>
  );
}

/** الوقت المتبقي بصيغة عربية مقرّبة (كما في Text(style: .relative)). */
function countdown(ms: number): string {
  const minutes = Math.max(1, Math.round(ms / 60000));
  if (minutes < 60) return minutes === 1 ? 'بعد دقيقة' : minutes === 2 ? 'بعد دقيقتين' : minutes <= 10 ? `بعد ${minutes} دقائق` : `بعد ${minutes} دقيقة`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return hours === 1 ? 'بعد ساعة' : hours === 2 ? 'بعد ساعتين' : hours <= 10 ? `بعد ${hours} ساعات` : `بعد ${hours} ساعة`;
  const days = Math.round(hours / 24);
  return days === 1 ? 'بعد يوم' : days === 2 ? 'بعد يومين' : days <= 10 ? `بعد ${days} أيام` : `بعد ${days} يوماً`;
}

/** يستخرج رقم هاتف من التعليمات إن وُجد (مع تطبيع الأرقام العربية). */
function phoneNumber(notes: string | undefined): string | null {
  if (!notes) return null;
  const normalized = notes.replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  const match = /(\+?\d[\d\s-]{7,}\d)/.exec(normalized);
  return match ? match[1].replace(/[\s-]/g, '') : null;
}
