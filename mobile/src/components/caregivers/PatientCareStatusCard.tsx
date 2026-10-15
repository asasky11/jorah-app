import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Pressable, View } from 'react-native';

import { InfoRow, StatTile } from '@/components/caregivers/shared';
import { Card, CardHeader, Divider, Ionicons, T } from '@/components/ui';
import {
  computePatientDailyStatus,
  isSummaryStale,
  postLocalNotification,
  relativeText,
  subscribeCareSummary,
  subscribeHealthSummary,
  type PatientDailyStatus,
  type SharedCareSummary,
  type SharedHealthSummary,
} from '@/lib/careShare';
import { MapsRequests, openInMaps } from '@/lib/maps';
import { formatTime, type ReminderItem } from '@/lib/model';
import type { LinkedPatient } from '@/lib/patientLink';
import { useNow } from '@/lib/useNow';
import { metrics, useColors } from '@/theme';

/**
 * بطاقة متابعة المريض لشريك الرعاية: جرعات اليوم، المتأخرة بدقائق التأخر، الجرعة التالية، آخر تأكيد،
 * مواعيد الأسبوعين، ومؤشرات الساعة إن شاركها المريض. تتحدث لحظياً من `users/{uid}/care/summary`.
 */
export function PatientCareStatusCard({ patient }: { patient: LinkedPatient }) {
  const colors = useColors();
  const now = useNow(60_000);
  const [state, setState] = useState<{ uid: string; summary: SharedCareSummary | null; waiting: boolean }>({ uid: patient.uid, summary: null, waiting: true });
  const [vitals, setVitals] = useState<SharedHealthSummary | null>(null);
  const notified = useRef(new Set<string>());
  // الحالة تخص المريض الحالي فقط؛ عند تبدّله نبدأ من الانتظار دون setState في الأثر.
  const summary = state.uid === patient.uid ? state.summary : null;
  const isWaiting = state.uid === patient.uid ? state.waiting : true;

  useEffect(() => {
    const uid = patient.uid;
    // بعد ٨ ثوانٍ دون بيانات نعرض إرشاداً بدل مؤشر التحميل.
    const timer = setTimeout(() => setState((s) => (s.uid === uid && s.summary !== null ? s : { uid, summary: null, waiting: false })), 8000);
    const unsubscribe = subscribeCareSummary(uid, (next) => {
      setState({ uid, summary: next, waiting: next === null });
    });
    const unsubscribeHealth = subscribeHealthSummary(patient.uid, setVitals);
    return () => {
      clearTimeout(timer);
      unsubscribe();
      unsubscribeHealth();
    };
  }, [patient.uid]);

  const status: PatientDailyStatus | null = summary ? computePatientDailyStatus(summary, now) : null;

  useEffect(() => {
    if (!status) return;
    for (const overdue of status.overdue) {
      if (notified.current.has(overdue.item.id)) continue;
      notified.current.add(overdue.item.id);
      postLocalNotification(`patientOverdue.${overdue.item.id}`, `${patient.name} لم يؤكد جرعته`, `${overdue.item.title} متأخرة ${overdue.minutesLate} دقيقة عن موعدها. اطمئن عليه.`);
    }
  }, [status, patient.name]);

  return (
    <Card>
      <CardHeader title="متابعة العلاج" icon="clipboard-outline" tint={colors.success} />
      {status ? (
        <Content status={status} vitals={vitals} patientName={patient.name} now={now} />
      ) : isWaiting ? (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 44 }}>
          <ActivityIndicator color={colors.success} />
          <T size={13} color={colors.textSecondary}>
            جارٍ تحميل جدول {patient.name}…
          </T>
        </View>
      ) : (
        <T size={13} color={colors.textSecondary} style={{ minHeight: 44 }}>
          لم يصل جدول {patient.name} بعد. يظهر هنا تلقائياً بعد أن يفتح تطبيق جرعة على هاتفه وهو مسجّل الدخول.
        </T>
      )}
    </Card>
  );
}

function Content({ status, vitals, patientName, now }: { status: PatientDailyStatus; vitals: SharedHealthSummary | null; patientName: string; now: number }) {
  const colors = useColors();
  return (
    <View style={{ gap: 4 }}>
      {status.isAlzheimerModeEnabled && (
        <View style={{ flexDirection: 'row', gap: 6, alignItems: 'flex-start', marginBottom: 6 }}>
          <Ionicons name="bulb-outline" size={16} color={colors.tint} />
          <T weight="semibold" size={12} color={colors.tint} style={{ flex: 1 }}>
            وضع رعاية الزهايمر مفعّل لدى {patientName}؛ تابع موقعه وتنبيهات النطاق الآمن في هذه الشاشة.
          </T>
        </View>
      )}

      <View style={{ flexDirection: 'row', gap: 10, paddingVertical: 4 }}>
        <StatTile value={`${status.takenDoses}/${status.totalDoses}`} title="جرعات اليوم" tint={colors.success} />
        <StatTile value={`${status.overdue.length}`} title="متأخرة" tint={status.overdue.length ? colors.alert : colors.textSecondary} />
        <StatTile value={status.nextDose ? formatTime(new Date(status.nextDose.time)) : '—'} title="الجرعة التالية" tint={colors.appointment} />
      </View>

      {status.overdue.length > 0 && (
        <>
          <Divider />
          {status.overdue.map(({ item, minutesLate }) => (
            <View key={item.id} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
              <Ionicons name="warning" size={20} color={colors.alert} style={{ width: 24, textAlign: 'center' }} />
              <View style={{ flex: 1, gap: 2 }}>
                <T weight="semibold" size={14}>
                  {item.title}
                </T>
                <T size={12} color={colors.alert}>
                  لم تُؤكَّد منذ {minutesLate} دقيقة (موعدها {formatTime(new Date(item.time))})
                </T>
              </View>
            </View>
          ))}
        </>
      )}

      <Divider />
      <InfoRow icon="checkmark-circle-outline" title="آخر تأكيد جرعة" value={status.lastConfirmation ? relativeText(status.lastConfirmation, now) : 'لا يوجد'} />

      <Divider />
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingTop: 4 }}>
        <Ionicons name="calendar-outline" size={15} color={colors.appointment} />
        <T weight="semibold" size={12} color={colors.appointment} style={{ flex: 1 }}>
          المواعيد القادمة
        </T>
        <T weight="bold" size={12} color={colors.appointment}>
          {status.upcomingAppointments.length}
        </T>
      </View>
      {status.upcomingAppointments.length === 0 ? (
        <T size={13} color={colors.textSecondary} style={{ minHeight: 36 }}>
          لا توجد مواعيد خلال الأسبوعين القادمين.
        </T>
      ) : (
        status.upcomingAppointments.map((appointment) => <AppointmentRow key={appointment.id} appointment={appointment} />)
      )}

      {vitals && (
        <>
          <Divider />
          <Vitals vitals={vitals} now={now} />
        </>
      )}

      <T size={11} color={colors.textSecondary} style={{ paddingTop: 6 }}>
        آخر مزامنة من هاتف المريض {relativeText(status.snapshotUpdatedAt, now)}.
      </T>
    </View>
  );
}

function AppointmentRow({ appointment }: { appointment: ReminderItem }) {
  const colors = useColors();
  const location = typeof appointment.location === 'string' ? appointment.location : '';
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, minHeight: metrics.minTouch, paddingVertical: 2 }}>
      <Ionicons name="medkit-outline" size={20} color={colors.appointment} style={{ width: 24, textAlign: 'center', marginTop: 2 }} />
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={14}>
          {appointment.title}
        </T>
        {appointment.detail ? (
          <T size={12} color={colors.textSecondary}>
            {appointment.detail}
          </T>
        ) : null}
        <T size={12} color={colors.textSecondary}>
          {new Date(appointment.time).toLocaleString('ar', { weekday: 'long', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' })}
        </T>
        {location ? (
          <Pressable onPress={() => openInMaps(MapsRequests.showAddress(location))} style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
            <Ionicons name="location-outline" size={14} color={colors.success} />
            <T weight="semibold" size={12} color={colors.success} numberOfLines={1}>
              {location}
            </T>
          </Pressable>
        ) : null}
      </View>
    </View>
  );
}

/** المؤشرات الحيوية من الساعة كما شاركها المريض: نبض، أكسجين، نوم، وتخطيط القلب إن وُجد. */
function Vitals({ vitals, now }: { vitals: SharedHealthSummary; now: number }) {
  const colors = useColors();
  const stale = isSummaryStale(vitals.updatedAt, now);
  return (
    <View style={{ gap: 6 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name="watch-outline" size={15} color={colors.alert} />
        <T weight="semibold" size={12} color={colors.alert} style={{ flex: 1 }}>
          مؤشرات الساعة
        </T>
        <T size={11} color={stale ? colors.warning : colors.textSecondary}>
          {relativeText(vitals.updatedAt, now)}
        </T>
      </View>
      <View style={{ flexDirection: 'row', gap: 10, paddingVertical: 4 }}>
        <StatTile value={vitals.heartRate != null ? `${Math.round(vitals.heartRate)}` : '—'} title="نبض/د" tint={colors.alert} />
        <StatTile value={vitals.bloodOxygen != null ? `${Math.round(vitals.bloodOxygen)}٪` : '—'} title="أكسجين" tint={(vitals.bloodOxygen ?? 100) < 90 ? colors.alert : colors.appointment} />
        <StatTile value={vitals.sleepHours != null ? vitals.sleepHours.toFixed(1) : '—'} title="ساعات نوم" tint={colors.appointment} />
      </View>
      {vitals.ecgVerdict && vitals.ecgVerdict !== 'normal' && (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <Ionicons name="pulse-outline" size={15} color={vitals.ecgVerdict === 'atrialFibrillation' ? colors.alert : colors.warning} />
          <T weight="semibold" size={12} color={vitals.ecgVerdict === 'atrialFibrillation' ? colors.alert : colors.warning} style={{ flex: 1 }}>
            {vitals.ecgVerdict === 'atrialFibrillation' ? 'آخر تخطيط قلب: رجفان أذيني، يستدعي مراجعة الطبيب' : 'آخر تخطيط قلب غير حاسم'}
          </T>
        </View>
      )}
      {vitals.systolic != null && vitals.diastolic != null && <InfoRow icon="water-outline" title="ضغط الدم" value={`${Math.round(vitals.systolic)}/${Math.round(vitals.diastolic)}`} />}
    </View>
  );
}
