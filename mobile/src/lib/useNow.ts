import { useEffect, useState } from 'react';

/** الوقت الحالي محدَّثاً كل دقيقة، لحالات مثل «متأخرة» و«بعد ١٠ دقائق» دون قراءة الساعة أثناء الرسم. */
export function useNow(intervalMs = 60_000): number {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    // التحديث على حدود الدقيقة (مثل TimelineView(.everyMinute) في iOS) لتظهر أزرار الجرعة لحظة حلول موعدها.
    let timer: ReturnType<typeof setInterval> | undefined;
    const align = setTimeout(() => {
      setNow(Date.now());
      timer = setInterval(() => setNow(Date.now()), intervalMs);
    }, intervalMs - (Date.now() % intervalMs));
    return () => {
      clearTimeout(align);
      clearInterval(timer);
    };
  }, [intervalMs]);
  return now;
}
