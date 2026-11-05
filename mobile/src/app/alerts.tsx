import { router } from 'expo-router';
import { useEffect, useMemo, type ReactNode } from 'react';
import { Linking, Pressable, ScrollView, View } from 'react-native';

import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, Ionicons, PillIcon, T, type IconName } from '@/components/ui';
import { dosageFormOf, dosageFormSpecs } from '@/lib/dosageForm';
import { agentMessageIcon, useInsights, type AgentMessage } from '@/lib/insights';
import { alertFeed, alertFeedIsEmpty, alertUrgentCount, formatDate, formatTime, type AlertFeed, type MedicationInfo, type ReminderItem } from '@/lib/model';
import { SFDA_SOURCE_URLS, sectionIcons, sectionTitles, sourceTitles, useSFDAAlerts, type SFDAAlert } from '@/lib/sfdaAlerts';
import { useStore } from '@/lib/store';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/**
 * شاشة التنبيهات والإشعارات (AlertsView في iOS): الجرعات الفائتة والمستحقة الآن مع إجراءات سريعة،
 * تنبيهات نفاد المخزون، أحداث اليوم المتبقية، ومواعيد الأسبوع القادم، ورسائل المساعد الذكي.
 */
export default function AlertsScreen() {
  const colors = useColors();
  const { snapshot } = useStore();
  const { messages, markMessagesViewed } = useInsights();
  // يُعاد التصنيف كل دقيقة لأن «فائت» و«مستحق الآن» يعتمدان على الوقت.
  const now = useNow();
  const feed = useMemo(() => alertFeed(snapshot, new Date(now)), [snapshot, now]);
  const sfda = useSFDAAlerts(snapshot.medications);
  // المطابقة لأدوية المريض أولاً، ثم الأحدث؛ وتُعرض ستة فقط مع رابط الصفحة الرسمية.
  const sfdaVisible = useMemo(() => {
    const matched = sfda.alerts.filter((a) => sfda.matches.has(a.id));
    const rest = sfda.alerts.filter((a) => !sfda.matches.has(a.id));
    return [...matched, ...rest].slice(0, 6);
  }, [sfda.alerts, sfda.matches]);

  // «تم القراءة»: فتح الشاشة يعلّم رسائل المساعد كمقروءة (markMessagesViewed في iOS).
  useEffect(() => {
    markMessagesViewed();
  }, [markMessagesViewed]);

  const openAppointment = (item: ReminderItem) => router.push(`/appointment/${item.id}`);
  const openMedication = (name: string) => router.push(`/medication/${encodeURIComponent(name)}`);

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="التنبيهات والإشعارات" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, paddingTop: 8, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false}>
        <SummaryCard feed={feed} />

        {messages.length > 0 && (
          <AlertSection title="من مساعد الرعاية الذكي" icon="sparkles" tint={colors.warning} count={messages.length}>
            {messages.slice(0, 6).map((message) => (
              <AgentMessageRow key={message.id} message={message} />
            ))}
          </AlertSection>
        )}

        {alertFeedIsEmpty(feed) && messages.length === 0 && (
          <Card style={{ alignItems: 'center', padding: 28, gap: 10 }}>
            <Ionicons name="shield-checkmark" size={40} color={colors.success} />
            <T weight="bold" size={16} center>
              لا توجد تنبيهات
            </T>
            <T size={13} color={colors.textSecondary} center>
              ستظهر هنا الجرعات الفائتة والمستحقة، وتنبيهات المخزون، والمواعيد القادمة.
            </T>
          </Card>
        )}

        {feed.overdue.length > 0 && (
          <AlertSection title="جرعات فائتة" icon="warning" tint={colors.alert} count={feed.overdue.length}>
            {feed.overdue.map((item) => (
              <DoseAlertRow key={item.id} item={item} tint={colors.alert} badge="فائتة" onOpen={() => openMedication(item.title)} />
            ))}
          </AlertSection>
        )}

        {feed.dueNow.length > 0 && (
          <AlertSection title="مستحقة الآن" icon="alarm" tint={colors.warning} count={feed.dueNow.length}>
            {feed.dueNow.map((item) => (
              <DoseAlertRow key={item.id} item={item} tint={colors.warning} badge="الآن" onOpen={() => openMedication(item.title)} />
            ))}
          </AlertSection>
        )}

        {feed.lowStock.length > 0 && (
          <AlertSection title="المخزون" icon="cube" tint={colors.alert} count={feed.lowStock.length}>
            {feed.lowStock.map((info) => (
              <LowStockRow key={info.name} info={info} onOpen={() => openMedication(info.name)} />
            ))}
          </AlertSection>
        )}

        {feed.laterToday.length > 0 && (
          <AlertSection title="لاحقاً اليوم" icon="time" tint={colors.appointment} count={feed.laterToday.length}>
            {feed.laterToday.map((item) => (
              <UpcomingRow key={item.id} item={item} showsDate={false} onOpen={item.type === 'appointment' ? () => openAppointment(item) : undefined} />
            ))}
          </AlertSection>
        )}

        {feed.upcomingAppointments.length > 0 && (
          <AlertSection title="مواعيد الأسبوع القادم" icon="calendar" tint={colors.appointment} count={feed.upcomingAppointments.length}>
            {feed.upcomingAppointments.map((item) => (
              <UpcomingRow key={item.id} item={item} showsDate onOpen={() => openAppointment(item)} />
            ))}
          </AlertSection>
        )}

        {sfdaVisible.length > 0 && (
          <AlertSection title="تحذيرات هيئة الغذاء والدواء" icon="shield-checkmark" tint={sfda.matches.size ? colors.alert : colors.primary} count={sfda.alerts.length}>
            {sfdaVisible.map((alert) => (
              <SFDAAlertRow key={alert.id} alert={alert} matched={sfda.matches.get(alert.id) ?? []} />
            ))}
            <Pressable onPress={() => Linking.openURL(SFDA_SOURCE_URLS.warnings).catch(() => undefined)} accessibilityRole="link" style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingTop: 4 }}>
              <Ionicons name="open-outline" size={14} color={colors.tint} />
              <T size={12} weight="semibold" color={colors.tint} style={{ flex: 1 }}>
                المرجع الرسمي: الهيئة العامة للغذاء والدواء (sfda.gov.sa){sfda.fetchedAt ? ` · حُدّث ${formatDate(new Date(sfda.fetchedAt), { day: 'numeric', month: 'short' })}` : ''}
              </T>
            </Pressable>
            {sfda.lastError ? <T size={11} color={colors.textSecondary}>{sfda.lastError}</T> : null}
          </AlertSection>
        )}
      </ScrollView>
    </View>
  );
}

// MARK: - الملخص

/** بطاقة علوية تلخّص عدد التنبيهات العاجلة. */
function SummaryCard({ feed }: { feed: AlertFeed }) {
  const colors = useColors();
  const urgent = alertUrgentCount(feed);
  const tint = urgent > 0 ? colors.alert : feed.dueNow.length === 0 ? colors.success : colors.warning;
  const message =
    urgent > 0
      ? `${feed.overdue.length} جرعة فائتة و${feed.lowStock.length} دواء يحتاج تعبئة.`
      : feed.dueNow.length > 0
        ? `لديك ${feed.dueNow.length} جرعة حان وقتها الآن.`
        : 'لا توجد تنبيهات عاجلة. كل شيء في وقته.';

  return (
    <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
      <View style={{ width: 52, height: 52 }}>
        <View style={{ width: 52, height: 52, borderRadius: 16, backgroundColor: colors.primary, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="medical" size={26} color="#fff" />
        </View>
        <View
          style={{
            position: 'absolute',
            bottom: -5,
            end: -5,
            width: 22,
            height: 22,
            borderRadius: 11,
            backgroundColor: tint,
            borderWidth: 1.5,
            borderColor: '#fff',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Ionicons name={urgent > 0 ? 'notifications' : 'notifications-outline'} size={11} color="#fff" />
        </View>
      </View>
      <View style={{ flex: 1, gap: 4 }}>
        <T weight="bold" size={16}>
          {urgent > 0 ? 'تنبيهات عاجلة' : 'أنت على المسار الصحيح'}
        </T>
        <T size={13} color={colors.textSecondary}>
          {message}
        </T>
      </View>
    </Card>
  );
}

/** قسم تنبيهات بترويسة ملونة وعدّاد. */
function AlertSection({ title, icon, tint, count, children }: { title: string; icon: IconName; tint: string; count: number; children: ReactNode }) {
  return (
    <Card>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 12 }}>
        <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: tint + '24', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={icon} size={15} color={tint} />
        </View>
        <T weight="bold" size={16} style={{ flex: 1 }}>
          {title}
        </T>
        <Badge text={String(count)} tint={tint} />
      </View>
      <View style={{ gap: 10 }}>{children}</View>
    </Card>
  );
}

function Badge({ text, tint }: { text: string; tint: string }) {
  return (
    <View style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 10, backgroundColor: tint + '24' }}>
      <T weight="bold" size={11} color={tint}>
        {text}
      </T>
    </View>
  );
}

// MARK: - الصفوف

/** جرعة فائتة أو مستحقة الآن مع أزرار: تم، تأجيل، تخطي. */
function DoseAlertRow({ item, tint, badge, onOpen }: { item: ReminderItem; tint: string; badge: string; onOpen: () => void }) {
  const colors = useColors();
  const { snapshot, markTaken, snooze, skip } = useStore();
  const medication = snapshot.medications.find((m) => m.name === item.title);

  return (
    <View style={{ padding: 12, borderRadius: 16, backgroundColor: colors.field, borderWidth: 1, borderColor: tint + '59', gap: 10 }}>
      <Pressable onPress={onOpen} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <View style={{ width: 44, height: 44, borderRadius: 12, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
          <PillIcon shape={medication?.shape ?? 'round'} color={medication?.color ?? 'white'} size={34} />
        </View>
        <View style={{ flex: 1, gap: 2 }}>
          <T weight="semibold" size={15}>
            {item.title}
          </T>
          {!!item.detail && (
            <T size={12} color={colors.textSecondary} numberOfLines={1}>
              {item.detail}
            </T>
          )}
        </View>
        <View style={{ alignItems: 'flex-end', gap: 4 }}>
          <T weight="bold" size={15}>
            {formatTime(new Date(item.time))}
          </T>
          <Badge text={badge} tint={tint} />
        </View>
      </Pressable>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <QuickAction title="تم التناول" icon="checkmark" tint={colors.success} prominent onPress={() => markTaken(item.id)} />
        <QuickAction title="تأجيل ١٥ د" icon="alarm-outline" tint={colors.warning} onPress={() => snooze(item.id)} />
        <QuickAction title="تخطي" icon="close" tint={colors.textSecondary} onPress={() => skip(item.id)} />
      </View>
    </View>
  );
}

function QuickAction({ title, icon, tint, prominent, onPress }: { title: string; icon: IconName; tint: string; prominent?: boolean; onPress: () => void }) {
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      style={({ pressed }) => ({
        flex: 1,
        height: 40,
        borderRadius: 12,
        backgroundColor: prominent ? tint : tint + '24',
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'center',
        gap: 4,
        opacity: pressed ? 0.8 : 1,
      })}
    >
      <Ionicons name={icon} size={14} color={prominent ? '#fff' : tint} />
      <T weight="bold" size={12} color={prominent ? '#fff' : tint} numberOfLines={1}>
        {title}
      </T>
    </Pressable>
  );
}

/** رسالة من المساعد الذكي: ملاحظة، أو تعديل أُجري، أو ملخص حالة. */
function AgentMessageRow({ message }: { message: AgentMessage }) {
  const colors = useColors();
  const tint = message.kind === 'insight' ? colors.warning : message.kind === 'change' ? colors.success : colors.appointment;
  const date = new Date(message.date);
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.field }}>
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={agentMessageIcon[message.kind]} size={18} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 3 }}>
        <T weight="semibold" size={15}>
          {message.title}
        </T>
        <T size={12} color={colors.textSecondary}>
          {message.body}
        </T>
        <T size={11} color={colors.textSecondary} style={{ opacity: 0.8 }}>
          {date.toLocaleDateString('ar', { weekday: 'short' })} {formatTime(date)}
        </T>
      </View>
    </View>
  );
}

/** تحذير رسمي من هيئة الغذاء والدواء، مع وسم الدواء المطابق إن وُجد. */
function SFDAAlertRow({ alert, matched }: { alert: SFDAAlert; matched: string[] }) {
  const colors = useColors();
  const tint = matched.length ? colors.alert : alert.section === 'drug' ? colors.warning : colors.primary;
  return (
    <Pressable onPress={() => Linking.openURL(alert.url).catch(() => undefined)} accessibilityRole="link" style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'flex-start', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.field, opacity: pressed ? 0.85 : 1 })}>
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={sectionIcons[alert.section]} size={18} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 4 }}>
        {matched.length ? <Badge text={`يخصّ ${matched.join('، ')}`} tint={colors.alert} /> : null}
        <T weight="semibold" size={14}>{alert.title}</T>
        {alert.summary ? <T size={12} color={colors.textSecondary} numberOfLines={3}>{alert.summary}</T> : null}
        <T size={11} color={colors.textSecondary} style={{ opacity: 0.8 }}>
          {sourceTitles[alert.source]} · {sectionTitles[alert.section]} · {alert.date}
        </T>
      </View>
      <Ionicons name="open-outline" size={14} color={colors.textSecondary} />
    </Pressable>
  );
}

/** تنبيه نفاد مخزون دواء. */
function LowStockRow({ info, onOpen }: { info: MedicationInfo; onOpen: () => void }) {
  const colors = useColors();
  const out = info.remainingCount <= 0;
  return (
    <Pressable
      onPress={onOpen}
      accessibilityRole="button"
      accessibilityHint="يفتح تفاصيل الدواء لإعادة التعبئة"
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.field, opacity: pressed ? 0.8 : 1 })}
    >
      <View style={{ width: 44, height: 44, borderRadius: 12, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
        <PillIcon shape={info.shape} color={info.color} size={34} />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15}>
          {info.name}
        </T>
        <T size={12} color={colors.alert}>
          {out ? 'نفدت العلبة، أعد التعبئة الآن' : `تبقّى ${info.remainingCount} ${dosageFormSpecs[dosageFormOf(info)].packageUnit} فقط`}
        </T>
      </View>
      <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />
    </Pressable>
  );
}

/** «تنبيه قبل يوم و٣ ساعات» من المدة بالثواني. */
function leadTimeText(seconds: number): string {
  const days = Math.floor(seconds / 86400);
  const hours = Math.floor((seconds % 86400) / 3600);
  const parts: string[] = [];
  if (days > 0) parts.push(days === 1 ? 'يوم' : days === 2 ? 'يومين' : `${days} أيام`);
  if (hours > 0) parts.push(hours === 1 ? 'ساعة' : hours === 2 ? 'ساعتين' : `${hours} ساعات`);
  return parts.length ? `تنبيه قبل ${parts.join(' و')}` : 'تنبيه في الوقت نفسه';
}

/** حدث قادم (جرعة أو موعد) مع وقته وتاريخه إن لزم. */
function UpcomingRow({ item, showsDate, onOpen }: { item: ReminderItem; showsDate: boolean; onOpen?: () => void }) {
  const colors = useColors();
  const isAppointment = item.type === 'appointment';
  const time = new Date(item.time);
  const parts = [
    ...(showsDate ? [formatDate(time)] : []),
    formatTime(time),
    ...(isAppointment && typeof item.reminderLeadTime === 'number' ? [leadTimeText(item.reminderLeadTime)] : []),
  ];
  return (
    <Pressable
      onPress={onOpen}
      disabled={!onOpen}
      accessibilityRole="button"
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.field, opacity: pressed ? 0.8 : 1 })}
    >
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: isAppointment ? colors.appointment : colors.success, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={isAppointment ? 'medkit' : 'medical'} size={18} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={15}>
          {item.title}
        </T>
        <T size={12} color={colors.textSecondary} numberOfLines={1}>
          {parts.join(' • ')}
        </T>
      </View>
      {isAppointment && <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />}
    </Pressable>
  );
}
