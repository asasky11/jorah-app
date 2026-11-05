import * as Location from 'expo-location';
import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { Modal, Pressable, View } from 'react-native';

import { openDirections } from '@/components/appointments/AppointmentRow';
import { Card, Ionicons, PrimaryButton, T } from '@/components/ui';
import { distanceMeters, isoDate, type ReminderItem } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** نصف قطر الوصول (م)، وسرعة المشي السريع (م/ث) وأدنى بُعد عن الوجهة لاعتبار التحرك «انتقالاً» (AppointmentArrivalMonitor في iOS). */
const ARRIVAL_RADIUS = 50;
const TRAVEL_SPEED = 1.5;
const TRAVEL_MIN_DISTANCE = 200;
/** بعد قول المريض «لم أصل بعد» يُعاد السؤال بعد هذه المدة إن بقي داخل النطاق. */
const REASK_MS = 10 * 60 * 1000;
const HOUR = 3600 * 1000;

const destinationOf = (item: ReminderItem) =>
  typeof item.destinationLatitude === 'number' && typeof item.destinationLongitude === 'number'
    ? { latitude: item.destinationLatitude, longitude: item.destinationLongitude }
    : null;

/** وجهة التوجيه: الإحداثيات المعروفة وإلا العنوان النصي. */
function directionsTarget(item: ReminderItem): string | null {
  const point = destinationOf(item);
  if (point) return `${point.latitude},${point.longitude}`;
  return item.location?.trim() ? item.location : null;
}

/**
 * سلوك المواعيد الطبية أثناء وقتها (iOS: AppointmentArrivalMonitor + نوافذ ContentView):
 * - عند حلول وقت الموعد: نافذة «حان وقت موعدك» مع بدء التوجيه على الخريطة.
 * - عند التحرك نحو الموقع بسرعة مشي أو قيادة: تُفتح الخريطة تلقائياً بالتوجيه.
 * - عند دخول نطاق الموقع: سؤال «هل وصلت إلى الموقع؟»، و«نعم» تؤكد الوصول وتسجّله على الموعد.
 * المراقبة تعمل والتطبيق مفتوح (تتبع المكان في الخلفية يحتاج مهمة نظام مستقلة).
 */
export function AppointmentPrompts() {
  const colors = useColors();
  const { snapshot, replaceItem } = useStore();
  const itemsRef = useRef(snapshot.items);
  itemsRef.current = snapshot.items;

  const [now, setNow] = useState(() => Date.now());
  const [dueID, setDueID] = useState<string | null>(null);
  const [arrivalQuestionID, setArrivalQuestionID] = useState<string | null>(null);
  const [arrivedID, setArrivedID] = useState<string | null>(null);

  const dueShown = useRef(new Set<string>());
  const geocoded = useRef(new Set<string>());
  const arrivalAnnounced = useRef(new Set<string>());
  const travelAnnounced = useRef(new Set<string>());

  // نبض كل نصف دقيقة: وقت الموعد ونافذة المراقبة يتغيران مع الزمن.
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), 30_000);
    return () => clearInterval(timer);
  }, []);

  const appointments = useMemo(() => snapshot.items.filter((item) => item.type === 'appointment' && item.status === 'pending'), [snapshot.items]);

  // حلول وقت الموعد (خلال ساعتين الماضيتين) ولم تُعرض نافذته بعد.
  useEffect(() => {
    if (dueID || arrivalQuestionID || arrivedID) return;
    const due = appointments
      .filter((item) => !item.arrivedAt && !dueShown.current.has(item.id))
      .filter((item) => {
        const time = new Date(item.time).getTime();
        return time <= now && time > now - 2 * HOUR;
      })
      .sort((a, b) => new Date(a.time).getTime() - new Date(b.time).getTime())[0];
    if (due) {
      dueShown.current.add(due.id);
      setDueID(due.id);
    }
  }, [appointments, now, dueID, arrivalQuestionID, arrivedID]);

  // تحويل عناوين المواعيد القادمة إلى إحداثيات (مرة واحدة لكل موعد) وحفظها على الموعد.
  useEffect(() => {
    const pending = appointments.filter((item) => item.location?.trim() && !destinationOf(item) && new Date(item.time).getTime() > now && !geocoded.current.has(item.id));
    if (pending.length === 0) return;
    let cancelled = false;
    (async () => {
      for (const item of pending) {
        geocoded.current.add(item.id);
        try {
          const [result] = await Location.geocodeAsync(item.location!);
          if (cancelled || !result) continue;
          const current = itemsRef.current.find((candidate) => candidate.id === item.id);
          if (current) replaceItem({ ...current, destinationLatitude: result.latitude, destinationLongitude: result.longitude });
        } catch {
          // لا إحداثيات لهذا العنوان؛ يبقى التوجيه بالعنوان النصي.
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [appointments, now, replaceItem]);

  // المواعيد المراقَبة: وجهة معروفة، لم يُؤكَّد وصولها، ضمن ثلاث ساعات قبل الموعد وبعده.
  const monitoredKey = appointments
    .filter((item) => destinationOf(item) && !item.arrivedAt)
    .filter((item) => Math.abs(new Date(item.time).getTime() - now) < 3 * HOUR)
    .map((item) => item.id)
    .join(',');

  useEffect(() => {
    if (!monitoredKey) return;
    let subscription: Location.LocationSubscription | null = null;
    let cancelled = false;
    (async () => {
      try {
        const permission = await Location.requestForegroundPermissionsAsync();
        if (!permission.granted || cancelled) return;
        subscription = await Location.watchPositionAsync({ accuracy: Location.Accuracy.Balanced, timeInterval: 10_000, distanceInterval: 20 }, (position) => {
          const here = { latitude: position.coords.latitude, longitude: position.coords.longitude };
          for (const id of monitoredKey.split(',')) {
            const item = itemsRef.current.find((candidate) => candidate.id === id);
            const target = item && destinationOf(item);
            if (!item || !target) continue;
            const distance = distanceMeters(here, target);

            if (distance <= ARRIVAL_RADIUS && !arrivalAnnounced.current.has(id)) {
              arrivalAnnounced.current.add(id);
              setDueID(null);
              setArrivalQuestionID(id);
              continue;
            }

            const untilStart = new Date(item.time).getTime() - Date.now();
            const speed = position.coords.speed ?? 0;
            if (!travelAnnounced.current.has(id) && speed >= TRAVEL_SPEED && distance > TRAVEL_MIN_DISTANCE && untilStart < HOUR && untilStart > -0.5 * HOUR) {
              travelAnnounced.current.add(id);
              setDueID(null);
              const destination = directionsTarget(item);
              if (destination) openDirections(destination).catch(() => undefined);
            }
          }
        });
        if (cancelled) subscription.remove();
      } catch {
        // بلا إذن أو خدمة موقع: تبقى نافذة «حان وقت موعدك» وزر التوجيه اليدوي.
      }
    })();
    return () => {
      cancelled = true;
      subscription?.remove();
    };
  }, [monitoredKey]);

  const itemOf = (id: string | null) => (id ? snapshot.items.find((item) => item.id === id) : undefined);
  const due = itemOf(dueID);
  const question = itemOf(arrivalQuestionID);
  const arrived = itemOf(arrivedID);

  const declineArrival = (id: string) => {
    setArrivalQuestionID(null);
    setTimeout(() => arrivalAnnounced.current.delete(id), REASK_MS);
  };

  const confirmArrival = (item: ReminderItem) => {
    replaceItem({ ...item, arrivedAt: isoDate(new Date()) });
    setArrivalQuestionID(null);
    setArrivedID(item.id);
  };

  return (
    <>
      {due ? (
        <PromptModal onClose={() => setDueID(null)}>
          <PromptHeader icon="medkit" tint="appointment" title="حان وقت موعدك" />
          <Card style={{ alignItems: 'center', gap: 8 }}>
            <T weight="bold" size={18} center>{due.title}</T>
            <T weight="bold" size={16} color={colors.warning}>{new Date(due.time).toLocaleTimeString('ar', { hour: 'numeric', minute: '2-digit' })}</T>
            {due.location ? <T size={13} color={colors.textSecondary} center>{due.location}</T> : null}
          </Card>
          {directionsTarget(due) ? (
            <>
              <PrimaryButton
                title="ابدأ التوجه إلى الموقع"
                icon="navigate"
                height={50}
                onPress={() => {
                  const destination = directionsTarget(due);
                  setDueID(null);
                  if (destination) openDirections(destination).catch(() => undefined);
                }}
              />
              <T size={12} color={colors.textSecondary} center>عند وصولك إلى الموقع سنسألك للتأكد من وصولك.</T>
            </>
          ) : null}
          <LaterButton title="لاحقاً" onPress={() => setDueID(null)} />
        </PromptModal>
      ) : null}

      {question ? (
        <PromptModal onClose={() => declineArrival(question.id)}>
          <PromptHeader icon="location" tint="success" title="هل وصلت إلى الموقع؟" />
          <Card style={{ alignItems: 'center', gap: 6 }}>
            <T weight="bold" size={17} center>يبدو أنك وصلت إلى موقع موعدك</T>
            <T size={14} weight="semibold" color={colors.textSecondary} center>{question.title}</T>
            {question.location ? <T size={13} color={colors.textSecondary} center>{question.location}</T> : null}
          </Card>
          <PrimaryButton title="نعم، وصلت" icon="checkmark-circle" height={50} onPress={() => confirmArrival(question)} />
          <LaterButton title="لم أصل بعد" onPress={() => declineArrival(question.id)} />
        </PromptModal>
      ) : null}

      {arrived ? (
        <PromptModal onClose={() => setArrivedID(null)}>
          <PromptHeader icon="business" tint="success" title="تأكيد الوصول" />
          <Card style={{ alignItems: 'center', gap: 6 }}>
            <T weight="bold" size={18} center>لقد وصلت إلى موقع المستشفى بنجاح</T>
            <T size={14} weight="semibold" color={colors.textSecondary} center>{arrived.title}</T>
            {arrived.location ? <T size={13} color={colors.textSecondary} center>{arrived.location}</T> : null}
          </Card>
          <PrimaryButton title="تم" icon="checkmark" height={48} onPress={() => setArrivedID(null)} />
        </PromptModal>
      ) : null}
    </>
  );
}

function PromptModal({ children, onClose }: { children: ReactNode; onClose: () => void }) {
  const colors = useColors();
  return (
    <Modal visible transparent animationType="fade" onRequestClose={onClose}>
      <View style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin, direction: 'rtl' }}>
        <View style={{ backgroundColor: colors.background, borderRadius: 24, padding: metrics.screenMargin, gap: metrics.cardSpacing }}>{children}</View>
      </View>
    </Modal>
  );
}

function PromptHeader({ icon, tint, title }: { icon: 'medkit' | 'location' | 'business'; tint: 'appointment' | 'success'; title: string }) {
  const colors = useColors();
  return (
    <View style={{ alignItems: 'center', gap: 10 }}>
      <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: colors[tint], alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={30} color="#fff" />
      </View>
      <T weight="bold" size={18} center>{title}</T>
    </View>
  );
}

function LaterButton({ title, onPress }: { title: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
      <T size={14} weight="semibold" color={colors.textSecondary}>{title}</T>
    </Pressable>
  );
}
