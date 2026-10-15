import * as LocalAuthentication from 'expo-local-authentication';
import { useCallback, useEffect, useRef, useState } from 'react';
import { AppState, Platform, type AppStateStatus } from 'react-native';

import type { IconName } from '@/components/ui';

/**
 * قفل التطبيق بالبصمة أو الوجه مع الرجوع إلى رمز الجهاز (Services/AppLockService.swift).
 *
 * الحالة على مستوى الوحدة (لا سياق) حتى يقرأها جذر التطبيق وشاشة الإعدادات معاً.
 * يُقفل عند الإقلاع وعند العودة من الخلفية إن كان الخيار مفعّلاً، ويحجب المحتوى عندما يكون التطبيق غير نشط.
 */

export type Biometry = 'none' | 'face' | 'fingerprint' | 'iris';

export const biometryTitles: Record<Biometry, string> = {
  face: 'التعرف على الوجه',
  fingerprint: 'بصمة الإصبع',
  iris: 'بصمة العين',
  none: 'رمز الجهاز',
};

export const biometryIcons: Record<Biometry, IconName> = {
  face: 'scan',
  fingerprint: 'finger-print',
  iris: 'eye',
  none: 'lock-closed',
};

interface LockState {
  isLocked: boolean;
  /** التطبيق غير نشط: يُحجب المحتوى دون طلب مصادقة. */
  isShielded: boolean;
  isAuthenticating: boolean;
  errorMessage: string | null;
  biometry: Biometry;
  canAuthenticate: boolean;
}

let state: LockState = {
  isLocked: false,
  isShielded: false,
  isAuthenticating: false,
  errorMessage: null,
  biometry: 'none',
  canAuthenticate: false,
};

const listeners = new Set<(next: LockState) => void>();

function update(change: Partial<LockState>) {
  state = { ...state, ...change };
  listeners.forEach((listener) => listener(state));
}

const unsupported = Platform.OS === 'web';

/** يستكشف نوع المصادقة المتاح على الجهاز؛ يُستدعى مرة عند أول استخدام. */
async function detectCapabilities(): Promise<void> {
  if (unsupported) return;
  try {
    const [hasHardware, types, level] = await Promise.all([
      LocalAuthentication.hasHardwareAsync(),
      LocalAuthentication.supportedAuthenticationTypesAsync(),
      LocalAuthentication.getEnrolledLevelAsync(),
    ]);
    const enrolled = hasHardware && level === LocalAuthentication.SecurityLevel.BIOMETRIC_STRONG;
    const weakEnrolled = hasHardware && level === LocalAuthentication.SecurityLevel.BIOMETRIC_WEAK;
    let biometry: Biometry = 'none';
    if (enrolled || weakEnrolled) {
      if (types.includes(LocalAuthentication.AuthenticationType.FACIAL_RECOGNITION)) biometry = 'face';
      else if (types.includes(LocalAuthentication.AuthenticationType.FINGERPRINT)) biometry = 'fingerprint';
      else if (types.includes(LocalAuthentication.AuthenticationType.IRIS)) biometry = 'iris';
    }
    update({ biometry, canAuthenticate: level !== LocalAuthentication.SecurityLevel.NONE });
  } catch {
    update({ biometry: 'none', canAuthenticate: false });
  }
}

let detection: Promise<void> | null = null;
export function ensureCapabilities(): Promise<void> {
  if (!detection) detection = detectCapabilities();
  return detection;
}

function messageFor(error: LocalAuthentication.LocalAuthenticationError | string): string | null {
  switch (error) {
    case 'user_cancel':
    case 'app_cancel':
    case 'system_cancel':
      return null;
    case 'not_enrolled':
      return 'لم تُسجَّل بصمة أو وجه على هذا الجهاز. سجّلها من إعدادات النظام أو استخدم رمز الجهاز.';
    case 'not_available':
      return 'المصادقة الحيوية غير متاحة على هذا الجهاز.';
    case 'passcode_not_set':
      return 'لا يوجد رمز قفل للجهاز. عيّن رمزاً من إعدادات النظام لتفعيل قفل التطبيق.';
    case 'lockout':
      return 'أُغلقت المصادقة الحيوية مؤقتاً بعد محاولات فاشلة. استخدم رمز الجهاز.';
    case 'authentication_failed':
      return 'لم يُتعرف عليك. أعد المحاولة.';
    default:
      return 'تعذّر التحقق. أعد المحاولة.';
  }
}

async function authenticate(reason: string): Promise<boolean> {
  await ensureCapabilities();
  if (unsupported) {
    update({ errorMessage: 'قفل التطبيق غير متاح على الويب.' });
    return false;
  }
  if (!state.canAuthenticate) {
    update({ errorMessage: messageFor('passcode_not_set') });
    return false;
  }
  try {
    const result = await LocalAuthentication.authenticateAsync({
      promptMessage: reason,
      cancelLabel: 'إلغاء',
      fallbackLabel: 'استخدام رمز الجهاز',
      disableDeviceFallback: false,
    });
    if (result.success) {
      update({ errorMessage: null });
      return true;
    }
    update({ errorMessage: messageFor(result.error) });
    return false;
  } catch {
    update({ errorMessage: 'تعذّر التحقق. أعد المحاولة.' });
    return false;
  }
}

export const appLock = {
  get state() {
    return state;
  },
  lock() {
    update({ isLocked: true });
  },
  setShielded(shielded: boolean) {
    update({ isShielded: shielded });
  },
  /** يطلب المصادقة ويفتح التطبيق عند نجاحها. */
  async unlock(): Promise<void> {
    if (!state.isLocked || state.isAuthenticating) return;
    update({ isAuthenticating: true });
    try {
      if (await authenticate('فتح تطبيق جرعة لعرض أدويتك وبياناتك الصحية')) update({ isLocked: false, errorMessage: null });
    } finally {
      update({ isAuthenticating: false });
    }
  },
  /** تحقق واحد قبل تفعيل الخيار من الإعدادات، حتى لا يُقفل المستخدم على نفسه. */
  async verifyBeforeEnabling(): Promise<boolean> {
    return authenticate('تأكيد تفعيل قفل تطبيق جرعة');
  },
};

/** يشترك في حالة القفل ويعيد الإجراءات. */
export function useAppLock() {
  const [current, setCurrent] = useState(state);
  useEffect(() => {
    listeners.add(setCurrent);
    ensureCapabilities();
    return () => {
      listeners.delete(setCurrent);
    };
  }, []);
  return {
    ...current,
    biometryTitle: biometryTitles[current.biometry],
    biometryIcon: biometryIcons[current.biometry],
    lock: appLock.lock,
    unlock: appLock.unlock,
    verifyBeforeEnabling: appLock.verifyBeforeEnabling,
    setShielded: appLock.setShielded,
  };
}

/**
 * يربط القفل بدورة حياة التطبيق: يقفل عند أول تحميل وعند العودة من الخلفية إن كان الخيار مفعّلاً،
 * ويحجب المحتوى أثناء عدم النشاط. يُستدعى مرة واحدة من جذر التطبيق.
 */
export function useAppLockLifecycle(enabled: boolean) {
  const initialized = useRef(false);
  const wentToBackground = useRef(false);

  useEffect(() => {
    if (enabled && !initialized.current) {
      initialized.current = true;
      appLock.lock();
    }
    if (!enabled) {
      update({ isLocked: false, isShielded: false });
    }
  }, [enabled]);

  const onChange = useCallback(
    (status: AppStateStatus) => {
      if (!enabled) return;
      if (status === 'background') {
        wentToBackground.current = true;
        appLock.setShielded(true);
      } else if (status === 'inactive') {
        appLock.setShielded(true);
      } else if (status === 'active') {
        appLock.setShielded(false);
        if (wentToBackground.current) {
          wentToBackground.current = false;
          appLock.lock();
        }
      }
    },
    [enabled]
  );

  useEffect(() => {
    const subscription = AppState.addEventListener('change', onChange);
    return () => subscription.remove();
  }, [onChange]);
}
