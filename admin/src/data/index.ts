import type { DataSource } from '../types';
import { MockDataSource } from './mock';

const forceMock = String(import.meta.env.VITE_USE_MOCK ?? '').toLowerCase() === 'true';
const hasKeys = Boolean(import.meta.env.VITE_FIREBASE_API_KEY && import.meta.env.VITE_FIREBASE_PROJECT_ID && import.meta.env.VITE_FIREBASE_APP_ID);

let instance: DataSource | null = null;

export async function getDataSource(): Promise<DataSource> {
  if (instance) return instance;
  if (!forceMock && hasKeys) {
    const { FirebaseDataSource } = await import('./firebase');
    instance = new FirebaseDataSource();
  } else {
    instance = new MockDataSource();
  }
  return instance;
}
