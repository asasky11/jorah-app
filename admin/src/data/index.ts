import type { DataSource } from '../types';
import { MockDataSource } from './mock';

/**
 * ترتيب الاختيار:
 *  1. VITE_USE_MOCK=true  → محاكاة دائماً.
 *  2. VITE_API_URL محدد وخادم Laravel يستجيب → خلفية admin-api.
 *  3. مفاتيح Firebase للويب موجودة → Firestore مباشرة.
 *  4. وإلا → محاكاة ببيانات تجريبية.
 */
const env = import.meta.env;
const forceMock = String(env.VITE_USE_MOCK ?? '').toLowerCase() === 'true';
const apiUrl = String(env.VITE_API_URL ?? '').replace(/\/$/, '');
const hasFirebaseKeys = Boolean(env.VITE_FIREBASE_API_KEY && env.VITE_FIREBASE_PROJECT_ID && env.VITE_FIREBASE_APP_ID);

let instance: DataSource | null = null;
/** سبب الرجوع إلى المحاكاة (يُعرض في شاشة الدخول). */
export let fallbackReason = '';

export async function getDataSource(): Promise<DataSource> {
  if (instance) return instance;
  if (!forceMock && apiUrl) {
    const { ApiDataSource, apiIsReachable } = await import('./api');
    if (await apiIsReachable(apiUrl)) return (instance = new ApiDataSource(apiUrl));
    fallbackReason = `تعذّر الوصول إلى خادم اللوحة (${apiUrl}). شغّل admin-api أو تحقق من VITE_API_URL.`;
  }
  if (!forceMock && hasFirebaseKeys) {
    const { FirebaseDataSource } = await import('./firebase');
    return (instance = new FirebaseDataSource());
  }
  return (instance = new MockDataSource());
}
