import AsyncStorage from '@react-native-async-storage/async-storage';
import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Crypto from 'expo-crypto';
import * as Linking from 'expo-linking';
import * as Notifications from 'expo-notifications';
import { router } from 'expo-router';
import { useEffect, useRef } from 'react';
import { Platform } from 'react-native';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  limit,
  onSnapshot,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  type DocumentData,
} from 'firebase/firestore';

import { db } from './firebase';
import {
  type Caregiver,
  type CaregiverRole,
  type GeoPoint,
  type ReminderItem,
  type ZoneEvent,
  defaultCaregiverNotifications,
  newID,
  isoDate,
} from './model';
import { useStore } from './store';

/**
 * جهة الدعوات والشريك من CareShareService.swift وLocationShareService.swift:
 * رموز الربط، تسجيل الدعوات، قبولها (تسجيل المتابع)، قوائم المتابعين، وقراءة ما ينشره المريض
 * (الموقع، تنبيهات النطاق، ملخص الرعاية، ملخص المؤشرات). النشر من جهة المريض في ملف آخر.
 *
 * المسارات: `invites/{code}`، `partnerInvites/{email}`، `users/{uid}/followers/{followerUID}`،
 * `users/{uid}/location/current|status`، `users/{uid}/locationAlerts/{id}`، `users/{uid}/care/summary`،
 * `users/{uid}/health/latest`.
 */

export const isCareShareAvailable = Boolean(db);

// MARK: - رمز الربط (InviteCode في Caregiver.swift)

/** صلاحية الرمز: عشر دقائق. */
export const INVITE_VALIDITY_MS = 10 * 60 * 1000;

export interface InviteCode {
  code: string;
  /** ملي ثانية. */
  createdAt: number;
  role: CaregiverRole;
}

export const inviteExpiresAt = (invite: InviteCode) => invite.createdAt + INVITE_VALIDITY_MS;
export const isInviteExpired = (invite: InviteCode, now = Date.now()) => inviteExpiresAt(invite) < now;
/** رابط الدعوة بمخطط التطبيق. */
export const inviteLink = (code: string) => `jorah://invite/${code}`;

export function isValidInviteCode(value: string): boolean {
  return /^[A-Z2-9]{6}$/.test(value) || /^[A-Za-z0-9_-]{43}$/.test(value);
}

const normalizeCode = (value: string) => (value.length === 6 ? value.toUpperCase() : value);

/** يستخرج رمز الربط من رابط التطبيق، أو رابط ويب، أو الرمز نفسه. */
export function inviteCodeFromScanned(text: string): string | null {
  const trimmed = text.trim();
  const match = /^(jorah|https?):\/\/([^/?#]*)([^?#]*)/i.exec(trimmed);
  if (match) {
    const scheme = match[1].toLowerCase();
    const segments = match[3].split('/').filter(Boolean);
    const last = segments[segments.length - 1];
    if (last && isValidInviteCode(last)) return normalizeCode(last);
    if (scheme === 'jorah' && match[2] && isValidInviteCode(match[2])) return normalizeCode(match[2]);
  }
  return isValidInviteCode(trimmed) ? normalizeCode(trimmed) : null;
}

/** الأحرف المسموحة في الرمز أثناء الكتابة (تنظيف حقل الإدخال). */
export function sanitizeCodeInput(value: string): string {
  return value.replace(/[^A-Za-z0-9_-]/g, '').slice(0, 43);
}

const BASE64URL = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/** رمز آمن من ٣٢ بايتاً عشوائياً بصيغة base64url (٤٣ حرفاً). */
export function generateInviteCode(role: CaregiverRole = 'viewOnly', now = Date.now()): InviteCode {
  const bytes = Crypto.getRandomBytes(32);
  let code = '';
  for (let i = 0; i < bytes.length; i += 3) {
    const b0 = bytes[i];
    const b1 = i + 1 < bytes.length ? bytes[i + 1] : 0;
    const b2 = i + 2 < bytes.length ? bytes[i + 2] : 0;
    const triple = (b0 << 16) | (b1 << 8) | b2;
    code += BASE64URL[(triple >> 18) & 63] + BASE64URL[(triple >> 12) & 63];
    if (i + 1 < bytes.length) code += BASE64URL[(triple >> 6) & 63];
    if (i + 2 < bytes.length) code += BASE64URL[triple & 63];
  }
  return { code, createdAt: now, role };
}

/** رمز الربط الحالي كما في CaregiverModel.currentInvite: يُعاد ما دام صالحاً وبنفس الصلاحية. */
let currentInvite: InviteCode | null = null;
export function currentOrNewInvite(role: CaregiverRole): InviteCode {
  if (currentInvite && !isInviteExpired(currentInvite) && currentInvite.role === role) return currentInvite;
  currentInvite = generateInviteCode(role);
  return currentInvite;
}

// MARK: - الأنواع

export interface FollowerRecord {
  uid: string;
  name: string;
  /** ملي ثانية؛ 0 قبل وصول ختم الخادم. */
  joinedAt: number;
  role: CaregiverRole;
  email?: string;
}

export interface PartnerInvite {
  contactKey: string;
  patientUID: string;
  patientName: string;
  code: string;
  relation: string;
  role: CaregiverRole;
  expiresAt: number;
}

export interface ResolvedInvite {
  code: string;
  patientUID: string;
  patientName: string;
  role: CaregiverRole;
  expiresAt: number | null;
}

export interface SharedLocation {
  point: GeoPoint;
  accuracy: number;
  updatedAt: number;
  isOutsideSafeZone: boolean;
  patientName: string;
}

export interface LocationAlert {
  id: string;
  date: number;
  kind: ZoneEvent['kind'];
  point: GeoPoint;
  patientName: string;
}

/** ما يراه الشريك من جدول المريض (SharedCareSummary). */
export interface SharedCareSummary {
  patientName: string;
  isAlzheimerModeEnabled: boolean;
  items: ReminderItem[];
  lastConfirmation: number | null;
  updatedAt: number;
}

export type ECGVerdict = 'normal' | 'atrialFibrillation' | 'inconclusive' | 'unknown';

export interface SharedHealthSummary {
  heartRate?: number;
  heartRateAt?: number;
  restingHeartRate?: number;
  bloodOxygen?: number;
  respiratoryRate?: number;
  systolic?: number;
  diastolic?: number;
  sleepHours?: number;
  ecgVerdict?: ECGVerdict;
  patientName: string;
  updatedAt: number;
}

export const isLocationStale = (location: SharedLocation, now = Date.now()) => now - location.updatedAt > 15 * 60 * 1000;
export const isSummaryStale = (updatedAt: number, now = Date.now()) => now - updatedAt > 6 * 3600 * 1000;

/** كم مضى على آخر تحديث بصيغة مقروءة (SharedLocation.ageText). */
export function ageText(timestamp: number, now = Date.now()): string {
  const minutes = Math.floor((now - timestamp) / 60000);
  if (minutes < 1) return 'الآن';
  if (minutes < 60) return `قبل ${minutes} دقيقة`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `قبل ${hours} ساعة`;
  return `قبل ${Math.floor(hours / 24)} يوم`;
}

/**
 * صيغة نسبية مسمّاة («قبل ٣ دقائق»، «أمس») كما في `.relative(presentation: .named)`.
 * مكتوبة يدوياً لأن Hermes على أندرويد لا يوفر Intl.RelativeTimeFormat (استدعاؤه يرمي
 * «undefined cannot be used as a constructor» ويُسقط بطاقة متابعة العلاج كلها).
 */
export function relativeText(timestamp: number, now = Date.now()): string {
  const diff = now - timestamp;
  const minutes = Math.round(diff / 60000);
  if (Math.abs(minutes) < 1) return 'الآن';
  const future = minutes < 0;
  const abs = Math.abs(minutes);
  const unit = (value: number, one: string, two: string, few: string, many: string) => {
    if (value === 1) return one;
    if (value === 2) return two;
    if (value >= 3 && value <= 10) return `${value} ${few}`;
    return `${value} ${many}`;
  };
  let text: string;
  if (abs < 60) text = unit(abs, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة');
  else {
    const hours = Math.round(abs / 60);
    if (hours < 24) text = unit(hours, 'ساعة', 'ساعتين', 'ساعات', 'ساعة');
    else {
      const days = Math.round(hours / 24);
      if (days === 1) return future ? 'غداً' : 'أمس';
      text = unit(days, 'يوم', 'يومين', 'أيام', 'يوماً');
    }
  }
  return future ? `بعد ${text}` : `قبل ${text}`;
}

// MARK: - الأخطاء

export type LinkErrorKind = 'unavailable' | 'notFound' | 'expired' | 'notSignedIn' | 'ownCode' | 'denied' | 'alreadyUsed' | 'changed';

export const linkErrorMessages: Record<LinkErrorKind, string> = {
  unavailable: 'المزامنة السحابية غير مفعّلة على هذا الجهاز.',
  notFound: 'الرمز غير معروف. تأكد أن المريض مسجّل الدخول بحسابه عند إنشاء الرمز، وأنك كتبته كما يظهر على هاتفه.',
  expired: 'انتهت صلاحية هذا الرمز. اطلب من المريض إنشاء رمز جديد.',
  notSignedIn: 'سجّل الدخول بحساب Google أو Apple أو البريد لربط حسابك بالمريض.',
  ownCode: 'هذا رمزك أنت. يُمسح من هاتف القريب الذي سيتابع رعايتك، لا من هاتفك.',
  denied: 'تعذّر الربط بهذا الرمز. اطلب من المريض إنشاء رمز جديد من «شركاء الرعاية ← رمز الربط» ثم أعد المحاولة.',
  alreadyUsed: 'استُخدم رابط الدعوة من قبل. اطلب من المريض إنشاء رابط جديد.',
  changed: 'تغيّرت صلاحية الدعوة. اطلب من المريض إنشاء رابط جديد.',
};

export class LinkError extends Error {
  constructor(public kind: LinkErrorKind) {
    super(linkErrorMessages[kind]);
    this.name = 'LinkError';
  }
}

/** رسالة عربية لأي خطأ (LinkError أو خطأ Firestore). */
export function errorMessage(error: unknown): string {
  if (error instanceof LinkError) return error.message;
  const code = (error as { code?: string })?.code ?? '';
  if (code === 'permission-denied') return linkErrorMessages.denied;
  if (code === 'unavailable') return 'تعذر الاتصال بالإنترنت. حاول مرة أخرى.';
  const message = (error as { message?: string })?.message;
  return message ? `تعذّر إتمام العملية: ${message}` : 'تعذّر إتمام العملية. حاول مرة أخرى.';
}

function requireDB() {
  if (!db) throw new LinkError('unavailable');
  return db;
}

const toMillis = (value: unknown): number | null => (value instanceof Timestamp ? value.toMillis() : null);
const asRole = (value: unknown): CaregiverRole => (value === 'editor' ? 'editor' : 'viewOnly');

// MARK: - جهة المريض: الدعوات

/** الرموز التي سُجّلت سحابياً في هذه الجلسة؛ إعادة فتح نافذة المشاركة لا تعيد الكتابة. */
const registeredInviteCodes = new Set<string>();

/**
 * يسجّل رمز الدعوة في `invites/{code}` ليتمكن الشريك من ربط حسابه.
 * الرمز الحالي يُعاد استخدامه عشر دقائق، فلا نكتبه مرتين: القواعد تسمح بإعادة تسجيله للمريض
 * نفسه، لكن تجنّب الكتابة المكررة أسرع ولا يعتمد على ذلك.
 */
export async function registerInvite(invite: InviteCode, patientUID: string, patientName: string): Promise<void> {
  const firestore = requireDB();
  const key = `${patientUID}|${invite.code}`;
  if (registeredInviteCodes.has(key)) return;
  await setDoc(doc(firestore, 'invites', invite.code), {
    patientUID,
    patientName: safeName(patientName),
    expiresAt: Timestamp.fromMillis(inviteExpiresAt(invite)),
    createdAt: Timestamp.fromMillis(invite.createdAt),
    role: invite.role,
  });
  registeredInviteCodes.add(key);
}

/** القواعد تشترط اسماً من ١ إلى ٨٠ حرفاً. */
export function safeName(name: string, fallback = 'المريض'): string {
  const trimmed = name.trim().slice(0, 80);
  return trimmed || fallback;
}

/** مفتاح الدعوة الموجّهة: البريد بحروف صغيرة؛ أرقام الجوال لا تصلح. */
export function partnerInviteKey(contact: string): string | null {
  const trimmed = contact.trim().toLowerCase();
  const parts = trimmed.split('@');
  if (parts.length !== 2 || !parts[1].includes('.') || trimmed.length > 254) return null;
  return trimmed;
}

/** يسجّل دعوة موجّهة ببريد القريب في `partnerInvites/{email}`. */
export async function registerPartnerInvite(params: {
  contact: string;
  patientUID: string;
  patientName: string;
  relation: string;
  invite: InviteCode;
}): Promise<void> {
  const key = partnerInviteKey(params.contact);
  if (!key) return;
  const firestore = requireDB();
  await setDoc(doc(firestore, 'partnerInvites', key), {
    patientUID: params.patientUID,
    patientName: safeName(params.patientName),
    code: params.invite.code,
    relation: params.relation.slice(0, 40) || 'أخرى',
    createdAt: Timestamp.fromMillis(params.invite.createdAt),
    expiresAt: Timestamp.fromMillis(inviteExpiresAt(params.invite)),
    role: params.invite.role,
  });
}

/** الدعوة الموجّهة إلى بريد المستخدم الحالي إن وُجدت ولم تنتهِ. */
export async function fetchPartnerInvite(email: string): Promise<PartnerInvite | null> {
  const key = partnerInviteKey(email);
  if (!db || !key) return null;
  try {
    const snapshot = await getDoc(doc(db, 'partnerInvites', key));
    const data = snapshot.data();
    if (!data) return null;
    const expiresAt = toMillis(data.expiresAt);
    if (typeof data.patientUID !== 'string' || typeof data.code !== 'string' || !expiresAt || expiresAt <= Date.now()) return null;
    return {
      contactKey: key,
      patientUID: data.patientUID,
      patientName: typeof data.patientName === 'string' ? data.patientName : 'المريض',
      code: data.code,
      relation: typeof data.relation === 'string' ? data.relation : '',
      role: asRole(data.role),
      expiresAt,
    };
  } catch {
    return null;
  }
}

export async function deletePartnerInvite(contactKey: string): Promise<void> {
  if (!db) return;
  try {
    await deleteDoc(doc(db, 'partnerInvites', contactKey));
  } catch {
    // الحذف اختياري؛ الدعوة تنتهي وحدها.
  }
}

// MARK: - جهة المريض: المتابعون

/** تدفق لحظي بالشركاء الذين ربطوا حسابهم بالمريض. */
export function subscribeFollowers(patientUID: string, onChange: (followers: FollowerRecord[]) => void): () => void {
  if (!db) {
    onChange([]);
    return () => {};
  }
  return onSnapshot(
    collection(db, 'users', patientUID, 'followers'),
    (snapshot) => {
      onChange(
        snapshot.docs.map((document) => {
          const data = document.data();
          return {
            uid: document.id,
            name: typeof data.name === 'string' ? data.name : 'شريك رعاية',
            joinedAt: toMillis(data.joinedAt) ?? 0,
            role: asRole(data.role),
            email: typeof data.email === 'string' ? data.email : undefined,
          };
        })
      );
    },
    () => onChange([])
  );
}

/** يحذف شريكاً مرتبطاً من السحاب؛ يقطع وصوله فوراً. */
export async function removeFollower(patientUID: string, followerUID: string): Promise<void> {
  if (!db) return;
  try {
    await deleteDoc(doc(db, 'users', patientUID, 'followers', followerUID));
  } catch {
    // لا شيء؛ قد يكون محذوفاً أصلاً.
  }
}

/**
 * منطق CaregiverModel.activate: يُفعَّل الشريك المطابق بالبريد ثم بالاسم، وإلا الشريك الوحيد المعلّق،
 * وإلا يُضاف شريك نشط جديد. يعيد القائمة الجديدة أو null إن لم يتغير شيء.
 */
export function activateFollower(caregivers: Caregiver[], follower: FollowerRecord): { updated?: Caregiver; added?: Caregiver } {
  const name = follower.name.trim();
  const email = follower.email?.trim().toLowerCase();
  const byEmail = email ? caregivers.findIndex((c) => c.phone.trim().toLowerCase() === email) : -1;
  const byName = caregivers.findIndex((c) => c.name.trim().localeCompare(name, 'ar', { sensitivity: 'accent' }) === 0);
  const pendingOnly = caregivers.filter((c) => c.status === 'pending');
  const index = byEmail >= 0 ? byEmail : byName >= 0 ? byName : pendingOnly.length === 1 ? caregivers.indexOf(pendingOnly[0]) : -1;
  if (index >= 0) {
    const current = caregivers[index];
    const updated: Caregiver = { ...current, status: 'active', role: follower.role, followerUID: follower.uid };
    if (byEmail >= 0 && byName < 0 && name && !current.name) updated.name = name;
    return { updated };
  }
  return {
    added: {
      id: newID(),
      name: name || 'شريك رعاية',
      relation: 'relative',
      phone: email ?? '',
      role: follower.role,
      notifications: defaultCaregiverNotifications(),
      status: 'active',
      addedAt: isoDate(new Date()),
      followerUID: follower.uid,
    },
  };
}

// MARK: - جهة الشريك: الحل والربط

/** يحل رمز الدعوة إلى بيانات المريض دون تسجيل أي ربط. */
export async function resolveInvite(code: string, followerUID: string | null | undefined): Promise<ResolvedInvite> {
  if (!db) throw new LinkError('unavailable');
  if (!followerUID) throw new LinkError('notSignedIn');
  const normalized = inviteCodeFromScanned(code);
  if (!normalized) throw new LinkError('notFound');
  const snapshot = await getDoc(doc(db, 'invites', normalized));
  const data = snapshot.data();
  if (!data || typeof data.patientUID !== 'string') throw new LinkError('notFound');
  const expiresAt = toMillis(data.expiresAt);
  if (expiresAt && expiresAt < Date.now()) throw new LinkError('expired');
  if (data.patientUID === followerUID) throw new LinkError('ownCode');
  if (typeof data.redeemedBy === 'string' && data.redeemedBy !== followerUID) throw new LinkError('alreadyUsed');
  return {
    code: normalized,
    patientUID: data.patientUID,
    patientName: typeof data.patientName === 'string' ? data.patientName : 'المريض',
    role: asRole(data.role),
    expiresAt,
  };
}

export interface LinkedPatientInfo {
  uid: string;
  name: string;
  code: string;
  linkedAt: string;
}

/**
 * يسجّل هذا الحساب متابعاً للمريض في `users/{patientUID}/followers/{followerUID}` ويستهلك الرمز ذرياً
 * (`redeemedBy`). `followerEmail` لا يُرسل إلا إن فوّض الشريك بإظهاره.
 */
export async function linkInvite(
  invite: ResolvedInvite,
  followerUID: string | null | undefined,
  followerName: string,
  followerEmail?: string | null
): Promise<LinkedPatientInfo> {
  const firestore = requireDB();
  if (!followerUID) throw new LinkError('notSignedIn');
  const inviteRef = doc(firestore, 'invites', invite.code);
  const followerRef = doc(firestore, 'users', invite.patientUID, 'followers', followerUID);
  const fields: DocumentData = {
    code: invite.code,
    name: safeName(followerName, 'شريك رعاية'),
    role: invite.role,
    joinedAt: serverTimestamp(),
  };
  const email = partnerInviteKey(followerEmail ?? '');
  if (email) fields.email = email;
  try {
    await runTransaction(firestore, async (tx) => {
      const snapshot = await tx.get(inviteRef);
      const data = snapshot.data();
      if (!data || data.patientUID !== invite.patientUID) throw new LinkError('notFound');
      const expiresAt = toMillis(data.expiresAt);
      if (!expiresAt || expiresAt <= Date.now()) throw new LinkError('expired');
      if (asRole(data.role) !== invite.role) throw new LinkError('changed');
      if (typeof data.redeemedBy === 'string') {
        if (data.redeemedBy !== followerUID) throw new LinkError('alreadyUsed');
      } else {
        tx.update(inviteRef, { redeemedBy: followerUID });
      }
      tx.set(followerRef, fields, { merge: true });
    });
  } catch (error) {
    if (error instanceof LinkError) throw error;
    if ((error as { code?: string })?.code === 'permission-denied') throw new LinkError('denied');
    throw error;
  }
  return { uid: invite.patientUID, name: invite.patientName, code: invite.code, linkedAt: isoDate(new Date()) };
}

// MARK: - جهة الشريك: القراءة اللحظية

export function subscribeLocation(patientUID: string, onChange: (location: SharedLocation | null) => void): () => void {
  if (!db) {
    onChange(null);
    return () => {};
  }
  return onSnapshot(
    doc(db, 'users', patientUID, 'location', 'current'),
    (snapshot) => {
      const data = snapshot.data();
      if (!data || typeof data.latitude !== 'number' || typeof data.longitude !== 'number') {
        onChange(null);
        return;
      }
      onChange({
        point: { latitude: data.latitude, longitude: data.longitude },
        accuracy: typeof data.accuracy === 'number' ? data.accuracy : 0,
        updatedAt: toMillis(data.updatedAt) ?? Date.now(),
        isOutsideSafeZone: data.isOutsideSafeZone === true,
        patientName: typeof data.patientName === 'string' ? data.patientName : 'المريض',
      });
    },
    () => onChange(null)
  );
}

/** حالة المشاركة لدى المريض: false إن أوقفها، وnull إن لم يُعلن حالة بعد. */
export function subscribeSharingStatus(patientUID: string, onChange: (isSharing: boolean | null) => void): () => void {
  if (!db) {
    onChange(null);
    return () => {};
  }
  return onSnapshot(
    doc(db, 'users', patientUID, 'location', 'status'),
    (snapshot) => {
      const value = snapshot.data()?.isSharing;
      onChange(typeof value === 'boolean' ? value : null);
    },
    () => onChange(null)
  );
}

/** آخر ٢٠ تنبيه خروج/عودة (الأحدث أولاً). */
export function subscribeAlerts(patientUID: string, onChange: (alerts: LocationAlert[]) => void): () => void {
  if (!db) {
    onChange([]);
    return () => {};
  }
  return onSnapshot(
    query(collection(db, 'users', patientUID, 'locationAlerts'), orderBy('date', 'desc'), limit(20)),
    (snapshot) => {
      const alerts: LocationAlert[] = [];
      for (const document of snapshot.docs) {
        const data = document.data();
        if (typeof data.latitude !== 'number' || typeof data.longitude !== 'number') continue;
        if (data.kind !== 'exit' && data.kind !== 'returned') continue;
        alerts.push({
          id: document.id,
          date: toMillis(data.date) ?? Date.now(),
          kind: data.kind,
          point: { latitude: data.latitude, longitude: data.longitude },
          patientName: typeof data.patientName === 'string' ? data.patientName : 'المريض',
        });
      }
      onChange(alerts);
    },
    () => onChange([])
  );
}

function parseCareSummary(data: DocumentData | undefined): SharedCareSummary | null {
  if (!data || typeof data.json !== 'string') return null;
  try {
    const parsed = JSON.parse(data.json) as Partial<SharedCareSummary> & { lastConfirmation?: string | number | null; updatedAt?: string | number };
    const server = toMillis(data.updatedAt);
    const parsedUpdated = typeof parsed.updatedAt === 'string' ? Date.parse(parsed.updatedAt) : typeof parsed.updatedAt === 'number' ? parsed.updatedAt : NaN;
    return {
      patientName: typeof parsed.patientName === 'string' ? parsed.patientName : (data.patientName as string) || 'المريض',
      isAlzheimerModeEnabled: parsed.isAlzheimerModeEnabled === true,
      items: Array.isArray(parsed.items) ? (parsed.items as ReminderItem[]) : [],
      lastConfirmation:
        typeof parsed.lastConfirmation === 'string' ? Date.parse(parsed.lastConfirmation) : typeof parsed.lastConfirmation === 'number' ? parsed.lastConfirmation : null,
      updatedAt: server ?? (Number.isNaN(parsedUpdated) ? Date.now() : parsedUpdated),
    };
  } catch {
    return null;
  }
}

/** تدفق لحظي لملخص جدول المريض من `users/{uid}/care/summary`. */
export function subscribeCareSummary(patientUID: string, onChange: (summary: SharedCareSummary | null) => void): () => void {
  if (!db) {
    onChange(null);
    return () => {};
  }
  return onSnapshot(
    doc(db, 'users', patientUID, 'care', 'summary'),
    (snapshot) => onChange(parseCareSummary(snapshot.data())),
    () => onChange(null)
  );
}

/**
 * قراءة واحدة لما يراه الشريك. ملاحظة: `users/{uid}/data/snapshot` (CloudSyncService.fetchSnapshot)
 * للمالك فقط بحسب القواعد، فالشريك يقرأ ملخص الرعاية بدلاً منها.
 */
export async function fetchCareSummary(patientUID: string): Promise<SharedCareSummary | null> {
  if (!db) return null;
  try {
    const snapshot = await getDoc(doc(db, 'users', patientUID, 'care', 'summary'));
    return parseCareSummary(snapshot.data());
  } catch {
    return null;
  }
}

/** ملخص مؤشرات الساعة من `users/{uid}/health/latest` (يبقى فارغاً إن لم يفعّل المريض مشاركته). */
export function subscribeHealthSummary(patientUID: string, onChange: (summary: SharedHealthSummary | null) => void): () => void {
  if (!db) {
    onChange(null);
    return () => {};
  }
  const num = (value: unknown) => (typeof value === 'number' ? value : undefined);
  return onSnapshot(
    doc(db, 'users', patientUID, 'health', 'latest'),
    (snapshot) => {
      const data = snapshot.data();
      if (!data) {
        onChange(null);
        return;
      }
      const verdict = data.ecgVerdict;
      onChange({
        heartRate: num(data.heartRate),
        heartRateAt: toMillis(data.heartRateAt) ?? undefined,
        restingHeartRate: num(data.restingHeartRate),
        bloodOxygen: num(data.bloodOxygen),
        respiratoryRate: num(data.respiratoryRate),
        systolic: num(data.systolic),
        diastolic: num(data.diastolic),
        sleepHours: num(data.sleepHours),
        ecgVerdict: verdict === 'normal' || verdict === 'atrialFibrillation' || verdict === 'inconclusive' || verdict === 'unknown' ? verdict : undefined,
        patientName: typeof data.patientName === 'string' ? data.patientName : 'المريض',
        updatedAt: toMillis(data.updatedAt) ?? Date.now(),
      });
    },
    () => onChange(null)
  );
}

// MARK: - حالة المريض اليومية (PatientDailyStatus)

export const LATE_THRESHOLD_MINUTES = 30;

export interface PatientDailyStatus {
  totalDoses: number;
  takenDoses: number;
  overdue: { item: ReminderItem; minutesLate: number }[];
  nextDose: ReminderItem | null;
  lastConfirmation: number | null;
  upcomingAppointments: ReminderItem[];
  isAlzheimerModeEnabled: boolean;
  snapshotUpdatedAt: number;
}

export function computePatientDailyStatus(summary: SharedCareSummary, now = Date.now()): PatientDailyStatus {
  const sorted = [...summary.items].sort((a, b) => Date.parse(a.time) - Date.parse(b.time));
  const today = new Date(now);
  const sameDay = (iso: string) => {
    const date = new Date(iso);
    return date.getFullYear() === today.getFullYear() && date.getMonth() === today.getMonth() && date.getDate() === today.getDate();
  };
  const doses = sorted.filter((item) => item.type === 'medication' && sameDay(item.time));
  const overdue: PatientDailyStatus['overdue'] = [];
  for (const item of doses) {
    if (item.status !== 'pending') continue;
    const minutes = Math.floor((now - Date.parse(item.time)) / 60000);
    if (minutes >= LATE_THRESHOLD_MINUTES) overdue.push({ item, minutesLate: minutes });
  }
  const nextDose = doses.find((item) => item.status === 'pending' && Date.parse(item.time) > now - LATE_THRESHOLD_MINUTES * 60000) ?? null;
  const confirmations = summary.items.filter((item) => item.status === 'taken' && item.completedAt).map((item) => Date.parse(item.completedAt as string));
  return {
    totalDoses: doses.length,
    takenDoses: doses.filter((item) => item.status === 'taken').length,
    overdue,
    nextDose,
    lastConfirmation: summary.lastConfirmation ?? (confirmations.length ? Math.max(...confirmations) : null),
    upcomingAppointments: sorted.filter((item) => item.type === 'appointment' && item.status === 'pending' && Date.parse(item.time) > now),
    isAlzheimerModeEnabled: summary.isAlzheimerModeEnabled,
    snapshotUpdatedAt: summary.updatedAt,
  };
}

// MARK: - إشعار محلي فوري

const notificationsUnavailable = Platform.OS === 'web' || (Platform.OS === 'android' && Constants.executionEnvironment === ExecutionEnvironment.StoreClient);

/** إشعار محلي فوري على هذا الجهاز (المريض عند قبول دعوة؛ الشريك عند تأخر جرعة أو خروج). */
export async function postLocalNotification(id: string, title: string, body: string): Promise<void> {
  if (notificationsUnavailable) return;
  try {
    await Notifications.scheduleNotificationAsync({ identifier: id, content: { title, body, sound: true }, trigger: null });
  } catch {
    // الإشعارات اختيارية.
  }
}

// MARK: - الخطافات

const lastSeenKey = (owner: string) => `jorah.followers.lastSeen.${owner}`;
let followerWatcherMounted = 0;

/**
 * يراقب `users/{uid}/followers` (watchFollowers في ContentView): أي شريك انضم بعد آخر فحص يُفعَّل محلياً
 * (updateCaregiver/addCaregiver) ويُعلَم به المريض بإشعار. أول مراقبة تُعدّ الموجودين معروفين.
 * يعمل نسخة واحدة فقط مهما تعدّدت نقاط التركيب.
 */
export function useFollowerWatcher(): void {
  const { account, owner, snapshot, addCaregiver, updateCaregiver } = useStore();
  const uid = account?.uid ?? null;
  const caregiversRef = useRef(snapshot.caregivers);
  const actions = useRef({ addCaregiver, updateCaregiver });
  useEffect(() => {
    caregiversRef.current = snapshot.caregivers;
    actions.current = { addCaregiver, updateCaregiver };
  }, [snapshot.caregivers, addCaregiver, updateCaregiver]);

  useEffect(() => {
    if (!uid || !owner || !db) return;
    if (followerWatcherMounted > 0) return;
    followerWatcherMounted += 1;
    let cancelled = false;
    let unsubscribe = () => {};
    (async () => {
      const stored = Number((await AsyncStorage.getItem(lastSeenKey(owner))) ?? 0);
      let lastSeen = stored;
      if (cancelled) return;
      unsubscribe = subscribeFollowers(uid, (followers) => {
        if (lastSeen === 0) {
          lastSeen = Math.max(Date.now(), ...followers.map((f) => f.joinedAt));
          AsyncStorage.setItem(lastSeenKey(owner), String(lastSeen));
          return;
        }
        const fresh = followers.filter((f) => f.joinedAt > lastSeen).sort((a, b) => a.joinedAt - b.joinedAt);
        const newest = fresh[fresh.length - 1];
        if (!newest) return;
        lastSeen = newest.joinedAt;
        AsyncStorage.setItem(lastSeenKey(owner), String(lastSeen));
        let caregivers = caregiversRef.current;
        for (const follower of fresh) {
          const result = activateFollower(caregivers, follower);
          if (result.updated) {
            actions.current.updateCaregiver(result.updated);
            caregivers = caregivers.map((c) => (c.id === result.updated!.id ? result.updated! : c));
          } else if (result.added) {
            actions.current.addCaregiver(result.added);
            caregivers = [...caregivers, result.added];
          }
        }
        postLocalNotification(`follower.${newest.uid}`, `${newest.name} وافق على متابعتك`, 'أصبح يرى جرعاتك ومواعيدك وموقعك حسب إعداداتك في تطبيق جرعة.');
      });
    })();
    return () => {
      cancelled = true;
      unsubscribe();
      followerWatcherMounted -= 1;
    };
  }, [uid, owner]);
}

/**
 * يعالج روابط `jorah://invite/CODE` (InviteLinkRouter.swift): عند وصول رابط دعوة والمستخدم مسجّل الدخول
 * يُفتح /join-invite بالرمز مملوءاً. يُركَّب مرة واحدة في جذر التطبيق.
 */
export function useInviteLinkHandler(): void {
  const url = Linking.useURL();
  const { account, isReady } = useStore();
  const handled = useRef<string | null>(null);
  const signedIn = Boolean(account && !account.isGuest);

  useEffect(() => {
    if (!url || !isReady || !signedIn) return;
    if (handled.current === url) return;
    const parsed = Linking.parse(url);
    if (parsed.scheme?.toLowerCase() !== 'jorah') return;
    const code = inviteCodeFromScanned(url);
    handled.current = url;
    if (!code) return;
    router.push({ pathname: '/join-invite', params: { code } });
  }, [url, isReady, signedIn]);
}
