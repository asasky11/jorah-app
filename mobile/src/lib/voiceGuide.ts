import * as Speech from 'expo-speech';
import { useCallback, useEffect, useRef, useState } from 'react';

import type { NotificationTone } from './model';

/**
 * مطابق لـ VoiceGuide.swift: قراءة التذكيرات بصوت عربي مسموع لمرضى الزهايمر وضعاف البصر.
 * يستخدم مزامنة الصوت المدمجة في النظام (expo-speech) بلغة «ar-SA» وبمعدل أبطأ قليلاً ليكون أوضح لكبار السن.
 */

export const VOICE_LANGUAGE = 'ar-SA';
/** أبطأ قليلاً من المعدل الافتراضي، كما في iOS (0.85 من المعدل الافتراضي). */
export const VOICE_RATE = 0.85;

/** هل تنطق النغمة التذكير بصوت مسموع؟ (SettingsModel.NotificationTone.speaksReminderAloud) */
export const speaksReminderAloud = (tone: NotificationTone) => tone === 'familiarVoice';

/** درجة صوت النطق (٠ إلى ١)؛ تضبطها شاشة الإعدادات من تفضيل المستخدم. */
let speechVolume = 1;
export const setSpeechVolume = (volume: number) => {
  speechVolume = Math.min(1, Math.max(0, volume));
};

export function speakArabic(text: string, callbacks?: { onDone?: () => void; onStopped?: () => void }) {
  Speech.speak(text, {
    language: VOICE_LANGUAGE,
    rate: VOICE_RATE,
    volume: speechVolume,
    onDone: callbacks?.onDone,
    onStopped: callbacks?.onStopped,
    onError: callbacks?.onDone,
  });
}

export async function stopSpeaking() {
  try {
    await Speech.stop();
  } catch {
    // لا شيء يُنطق حالياً.
  }
}

/**
 * موجّه صوتي كما في VoiceGuide: `speak` ينطق النص أو يوقف النطق الجاري إن ضُغط الزر أثناء الكلام،
 * و`isSpeaking` لتبديل أيقونة الزر. يوقف النطق تلقائياً عند إزالة الشاشة.
 */
export function useVoiceGuide() {
  const [isSpeaking, setSpeaking] = useState(false);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      stopSpeaking();
    };
  }, []);

  const stop = useCallback(() => {
    setSpeaking(false);
    stopSpeaking();
  }, []);

  const speak = useCallback(
    (text: string) => {
      if (isSpeaking) {
        stop();
        return;
      }
      setSpeaking(true);
      const finish = () => {
        if (mounted.current) setSpeaking(false);
      };
      speakArabic(text, { onDone: finish, onStopped: finish });
    },
    [isSpeaking, stop]
  );

  return { isSpeaking, speak, stop };
}
