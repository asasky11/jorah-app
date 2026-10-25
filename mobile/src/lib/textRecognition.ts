import * as ImagePicker from 'expo-image-picker';
import { Platform } from 'react-native';

/**
 * قراءة النص من صورة على الجهاز (نظير PrescriptionTextRecognizer.swift في iOS الذي يستخدم Vision).
 * على أندرويد نستخدم ML Kit عبر @react-native-ml-kit/text-recognition، وهي وحدة أصلية: متاحة في
 * بناء التطوير أو APK، وغير متاحة في Expo Go أو الويب؛ لذا تُحمَّل كسولاً ويُفحص توفرها قبل عرض الأزرار.
 *
 * ملاحظة: نموذج ML Kit المضمّن يقرأ الحروف اللاتينية والأرقام بدقة (أسماء الأدوية على العبوات وفي
 * الوصفات، والتواريخ والأوقات في رسائل المواعيد)، أما الكلمات العربية فقد تُقرأ جزئياً أو تُهمل.
 */

type TextRecognitionModule = typeof import('@react-native-ml-kit/text-recognition');

let ocrModule: TextRecognitionModule | null | undefined;

function loadModule(): TextRecognitionModule | null {
  if (Platform.OS === 'web') return null;
  if (ocrModule !== undefined) return ocrModule;
  try {
    // eslint-disable-next-line @typescript-eslint/no-require-imports
    ocrModule = require('@react-native-ml-kit/text-recognition') as TextRecognitionModule;
  } catch {
    ocrModule = null;
  }
  return ocrModule;
}

/** هل قراءة النص من الصور متاحة في هذا البناء؟ */
export const isTextRecognitionAvailable = (): boolean => loadModule() !== null;

/**
 * يقرأ النص الكامل من صورة محلية (file://) سطراً سطراً بترتيب الكتل كما يراها ML Kit؛
 * `null` عند فشل القراءة أو غياب الوحدة، وسلسلة فارغة إن لم يُعثر على نص.
 */
export async function recognizeText(uri: string): Promise<string | null> {
  const module = loadModule();
  if (!module) return null;
  try {
    const result = await module.default.recognize(uri);
    const lines = result.blocks.flatMap((block) => block.lines.map((line) => line.text.trim())).filter((line) => line.length > 0);
    return lines.length ? lines.join('\n') : (result.text ?? '').trim();
  } catch (error) {
    console.warn('تعذر قراءة النص من الصورة:', error);
    return null;
  }
}

export type ImageSource = 'camera' | 'library';

/**
 * يلتقط صورة بالكاميرا أو يختارها من الصور ويعيد مسارها المحلي؛ `null` عند الإلغاء،
 * و`'denied'` إن رُفض إذن الكاميرا. الصورة تُصغَّر إلى جودة ٠٫٨ لتسريع القراءة.
 */
export async function pickImage(source: ImageSource): Promise<string | null | 'denied'> {
  if (source === 'camera') {
    const permission = await ImagePicker.requestCameraPermissionsAsync();
    if (!permission.granted) return 'denied';
    const result = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], quality: 0.8 });
    return result.canceled ? null : (result.assets[0]?.uri ?? null);
  }
  const result = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'], quality: 0.8 });
  return result.canceled ? null : (result.assets[0]?.uri ?? null);
}

export type ImageTextResult =
  | { kind: 'text'; text: string }
  | { kind: 'cancelled' }
  | { kind: 'denied' }
  | { kind: 'unreadable' };

/** يلتقط أو يختار صورة ثم يقرأ نصها، ويلخّص النتيجة للواجهة. */
export async function captureImageText(source: ImageSource): Promise<ImageTextResult> {
  const uri = await pickImage(source);
  if (uri === 'denied') return { kind: 'denied' };
  if (!uri) return { kind: 'cancelled' };
  const text = await recognizeText(uri);
  if (!text) return { kind: 'unreadable' };
  return { kind: 'text', text };
}
