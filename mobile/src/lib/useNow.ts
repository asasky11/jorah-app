import { useEffect, useState } from 'react';

/** الوقت الحالي محدَّثاً كل دقيقة، لحالات مثل «متأخرة» و«بعد ١٠ دقائق» دون قراءة الساعة أثناء الرسم. */
export function useNow(intervalMs = 60_000): number {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), intervalMs);
    return () => clearInterval(timer);
  }, [intervalMs]);
  return now;
}
