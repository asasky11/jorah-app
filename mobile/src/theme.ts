import { createContext, useContext } from 'react';
import { useColorScheme } from 'react-native';

/** تجاوز المظهر من الإعدادات (تلقائي / داكن / فاتح)؛ يضبطه جذر التطبيق. */
export const AppearanceContext = createContext<'system' | 'dark' | 'light'>('system');

/** المخطط الفعلي بعد تطبيق تفضيل المستخدم. */
export function useScheme(): 'light' | 'dark' {
  const system = useColorScheme();
  const preference = useContext(AppearanceContext);
  if (preference === 'dark' || preference === 'light') return preference;
  return system === 'dark' ? 'dark' : 'light';
}

/** ألوان «جرعة» كما في تطبيق iOS (JorahTheme.swift و DESIGN.md). */
const palette = {
  primary: '#0E3A5A',
  success: '#2D8A6B',
  alert: '#D9534F',
  warning: '#D99B26',
  appointment: '#3B6E9E',
};

const light = {
  ...palette,
  background: '#F7F9FA',
  card: 'rgba(255,255,255,0.86)',
  cardBorder: 'rgba(14,58,90,0.08)',
  textPrimary: '#0E3A5A',
  textSecondary: '#5B6B78',
  separator: '#E2E8F0',
  tint: '#0E3A5A',
  field: 'rgba(14,58,90,0.06)',
};

const dark: typeof light = {
  ...palette,
  background: '#121B22',
  card: 'rgba(26,34,40,0.92)',
  cardBorder: 'rgba(255,255,255,0.06)',
  textPrimary: '#FFFFFF',
  textSecondary: '#94A3B8',
  separator: '#1E293B',
  tint: '#8CC4E8',
  field: 'rgba(255,255,255,0.07)',
};

export type Colors = typeof light;

export function useColors(): Colors {
  return useScheme() === 'dark' ? dark : light;
}

export const metrics = {
  screenMargin: 16,
  cardSpacing: 14,
  cardPadding: 16,
  cardRadius: 20,
  innerRadius: 14,
  buttonHeight: 48,
  minTouch: 44,
  fieldHeight: 50,
  chipHeight: 40,
  /** سقف تكبير خط النظام حتى لا يتجاوز النص حدود الأزرار والخانات ثابتة الارتفاع. */
  maxFontScale: 1.25,
};

export const fonts = {
  regular: 'Cairo_400Regular',
  semibold: 'Cairo_600SemiBold',
  bold: 'Cairo_700Bold',
};

/** ألوان حبات الدواء كما في PillColor في iOS. */
export const pillColors: Record<string, string> = {
  white: '#F2F2F2',
  yellow: '#F2C94C',
  blue: '#5B9BD5',
  red: '#E06464',
  green: '#6CBF84',
  orange: '#F2994A',
  pink: '#F08BB4',
};
