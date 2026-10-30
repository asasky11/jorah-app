import { initializeApp } from 'firebase/app';
import {
  GoogleAuthProvider, browserLocalPersistence, getAuth, onAuthStateChanged, setPersistence,
  signInWithEmailAndPassword, signInWithPopup, signOut as fbSignOut,
} from 'firebase/auth';
import {
  Timestamp, addDoc, collection, collectionGroup, deleteDoc, doc, getDoc, getDocs, limit,
  getFirestore, orderBy, query, serverTimestamp, setDoc, updateDoc,
} from 'firebase/firestore';
import type {
  AdminInvite, AdminMember, AppUser, AuditEntry, DataSource, Role, SessionUser, Settings, Stats,
  UserMedicalDetail, UserQuery, UserStatus,
} from '../types';

export const firebaseConfig = {
  apiKey: import.meta.env.VITE_FIREBASE_API_KEY as string | undefined,
  authDomain: import.meta.env.VITE_FIREBASE_AUTH_DOMAIN as string | undefined,
  projectId: import.meta.env.VITE_FIREBASE_PROJECT_ID as string | undefined,
  storageBucket: import.meta.env.VITE_FIREBASE_STORAGE_BUCKET as string | undefined,
  messagingSenderId: import.meta.env.VITE_FIREBASE_MESSAGING_SENDER_ID as string | undefined,
  appId: import.meta.env.VITE_FIREBASE_APP_ID as string | undefined,
};

export const isFirebaseConfigured = Boolean(firebaseConfig.apiKey && firebaseConfig.projectId && firebaseConfig.appId);

const toIso = (v: unknown): string => {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (typeof v === 'string') return v;
  return new Date(0).toISOString();
};

/**
 * مصدر بيانات Firebase الحقيقي.
 *
 * مجموعات اللوحة في Firestore (انظر firestore.rules):
 *   admins/{uid}            — عضوية الفريق ودوره
 *   adminInvites/{email}    — دعوات معلّقة (المعرّف = البريد بحروف صغيرة)
 *   adminAudit/{id}         — سجل النشاط
 *   adminSettings/general   — إعدادات اللوحة
 *   userModeration/{uid}    — حالة تعطيل حساب مستخدم التطبيق
 *
 * قائمة المستخدمين تُشتق من مستندات users/{uid}/data/snapshot (للمالك فقط) أو
 * users/{uid}/location/status (للموظفين) عبر استعلام مجموعة. للحصول على قائمة كاملة
 * من Firebase Auth يلزم Cloud Function بصلاحيات Admin SDK (انظر README).
 */
export class FirebaseDataSource implements DataSource {
  readonly mode = 'firebase' as const;
  private app = initializeApp(firebaseConfig);
  private auth = getAuth(this.app);
  private db = getFirestore(this.app);

  onAuthChange(cb: (u: SessionUser | null) => void) {
    return onAuthStateChanged(this.auth, (u) => cb(u ? { uid: u.uid, email: u.email ?? '', displayName: u.displayName ?? u.email ?? '', photoURL: u.photoURL ?? undefined } : null));
  }
  async signInWithGoogle() {
    await setPersistence(this.auth, browserLocalPersistence);
    await signInWithPopup(this.auth, new GoogleAuthProvider());
  }
  async signInWithEmail(email: string, password: string) {
    await setPersistence(this.auth, browserLocalPersistence);
    await signInWithEmailAndPassword(this.auth, email, password);
  }
  async signOut() { await fbSignOut(this.auth); }

  async resolveMembership(user: SessionUser) {
    const snap = await getDoc(doc(this.db, 'admins', user.uid));
    if (snap.exists()) {
      const d = snap.data();
      if (d.status !== 'active') return null;
      await updateDoc(snap.ref, { lastSeenAt: serverTimestamp() }).catch(() => {});
      const m: AdminMember = { uid: user.uid, email: d.email ?? user.email, displayName: d.displayName ?? user.displayName, role: d.role as Role, status: 'active', createdAt: toIso(d.createdAt), lastSeenAt: new Date().toISOString() };
      await this.log(m, 'auth.login');
      return m;
    }
    // قبول دعوة معلّقة بنفس البريد
    const email = user.email.trim().toLowerCase();
    if (!email) return null;
    const inv = await getDoc(doc(this.db, 'adminInvites', email));
    if (!inv.exists()) return null;
    const d = inv.data();
    if (d.expiresAt instanceof Timestamp && d.expiresAt.toMillis() < Date.now()) return null;
    const member = { email, displayName: user.displayName || email, role: d.role as Role, status: 'active', createdAt: serverTimestamp(), invitedBy: d.invitedBy ?? null };
    await setDoc(doc(this.db, 'admins', user.uid), member);
    await deleteDoc(inv.ref).catch(() => {});
    const m: AdminMember = { uid: user.uid, email, displayName: member.displayName, role: member.role, status: 'active', createdAt: new Date().toISOString() };
    await this.log(m, 'auth.login', undefined, 'قبول دعوة');
    return m;
  }

  private async log(actor: AdminMember, action: AuditEntry['action'], target?: string, details?: string) {
    await addDoc(collection(this.db, 'adminAudit'), { at: serverTimestamp(), actorUid: actor.uid, actorName: actor.displayName, actorRole: actor.role, action, target: target ?? null, details: details ?? null });
  }

  private usersCache: AppUser[] | null = null;
  private async loadUsers(): Promise<AppUser[]> {
    if (this.usersCache) return this.usersCache;
    const moderation = new Map<string, boolean>();
    const modSnap = await getDocs(collection(this.db, 'userModeration')).catch(() => null);
    modSnap?.forEach((d) => moderation.set(d.id, Boolean(d.data().disabled)));

    const users = new Map<string, AppUser>();
    const base = (uid: string): AppUser => ({ uid, displayName: `مستخدم ${uid.slice(0, 6)}`, email: '', kind: 'patient', status: moderation.get(uid) ? 'disabled' : 'active', platform: 'ios', alzheimerMode: false, createdAt: new Date(0).toISOString(), lastActiveAt: new Date(0).toISOString(), medicationCount: 0, caregiverCount: 0, adherence: 0 });

    // للموظفين: مستندات الحالة (اسم المريض وآخر تحديث)
    const statusSnap = await getDocs(collectionGroup(this.db, 'location')).catch(() => null);
    statusSnap?.forEach((d) => {
      if (d.id !== 'status') return;
      const uid = d.ref.parent.parent!.id;
      const u = users.get(uid) ?? base(uid);
      u.displayName = d.data().patientName ?? u.displayName;
      u.lastActiveAt = toIso(d.data().updatedAt);
      users.set(uid, u);
    });
    // للمالك: اللقطة الكاملة (تحوي بيانات طبية) — تُستخدم فقط للعدّ
    const dataSnap = await getDocs(collectionGroup(this.db, 'data')).catch(() => null);
    dataSnap?.forEach((d) => {
      if (d.id !== 'snapshot') return;
      const uid = d.ref.parent.parent!.id;
      const u = users.get(uid) ?? base(uid);
      u.lastActiveAt = toIso(d.data().updatedAt);
      try {
        const json = JSON.parse(d.data().json ?? '{}');
        u.medicationCount = Array.isArray(json.medications) ? json.medications.length : 0;
        u.caregiverCount = Array.isArray(json.caregivers) ? json.caregivers.length : 0;
        u.alzheimerMode = Boolean(json.profile?.alzheimerMode);
        u.displayName = json.profile?.name ?? u.displayName;
        u.kind = u.caregiverCount > 0 ? 'both' : 'patient';
      } catch { /* ignore */ }
      users.set(uid, u);
    });
    this.usersCache = [...users.values()].sort((a, b) => b.lastActiveAt.localeCompare(a.lastActiveAt));
    return this.usersCache;
  }

  async getStats(): Promise<Stats> {
    const u = await this.loadUsers();
    const since7 = Date.now() - 7 * 864e5;
    const days = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
    const weeklyActive = Array.from({ length: 7 }, (_, i) => {
      const d = new Date(); d.setDate(d.getDate() - (6 - i)); d.setHours(0, 0, 0, 0);
      const end = d.getTime() + 864e5;
      return { day: days[d.getDay()], count: u.filter((x) => { const t = new Date(x.lastActiveAt).getTime(); return t >= d.getTime() && t < end; }).length };
    });
    return {
      totalUsers: u.length,
      activeUsers: u.filter((x) => new Date(x.lastActiveAt).getTime() >= since7).length,
      caregivers: u.filter((x) => x.kind !== 'patient').length,
      medications: u.reduce((a, x) => a + x.medicationCount, 0),
      newThisWeek: u.filter((x) => new Date(x.createdAt).getTime() >= since7).length,
      disabledUsers: u.filter((x) => x.status === 'disabled').length,
      weeklyActive,
      platforms: { ios: u.filter((x) => x.platform === 'ios').length, android: u.filter((x) => x.platform === 'android').length },
    };
  }
  async listUsers(q: UserQuery) {
    const s = (q.search ?? '').trim().toLowerCase();
    return (await this.loadUsers()).filter((u) =>
      (!s || u.displayName.toLowerCase().includes(s) || u.uid.includes(s))
      && (!q.status || q.status === 'all' || u.status === q.status)
      && (!q.kind || q.kind === 'all' || u.kind === q.kind)
      && (!q.platform || q.platform === 'all' || u.platform === q.platform));
  }
  async getUser(uid: string) { return (await this.loadUsers()).find((u) => u.uid === uid) ?? null; }
  async getUserMedical(uid: string): Promise<UserMedicalDetail | null> {
    const snap = await getDoc(doc(this.db, 'users', uid, 'data', 'snapshot'));
    if (!snap.exists()) return null;
    try {
      const json = JSON.parse(snap.data().json ?? '{}');
      const meds = Array.isArray(json.medications) ? json.medications : [];
      return {
        medications: meds.map((m: Record<string, unknown>) => ({ name: String(m.name ?? ''), dose: String(m.dose ?? ''), schedule: String(m.schedule ?? ''), stock: Number(m.stock ?? 0) })),
        conditions: Array.isArray(json.profile?.conditions) ? json.profile.conditions : [],
        lastDoses: [],
      };
    } catch { return null; }
  }
  async setUserStatus(uid: string, status: UserStatus, actor: AdminMember) {
    await setDoc(doc(this.db, 'userModeration', uid), { disabled: status === 'disabled', updatedAt: serverTimestamp(), updatedBy: actor.uid }, { merge: true });
    const u = this.usersCache?.find((x) => x.uid === uid); if (u) u.status = status;
    await this.log(actor, status === 'disabled' ? 'user.disable' : 'user.enable', uid, u?.displayName);
  }
  async deleteUser(uid: string, actor: AdminMember) {
    // حذف البيانات القابلة للحذف من المتصفح؛ حذف حساب Auth يحتاج Admin SDK (Cloud Function).
    for (const sub of ['data', 'location', 'health', 'care']) {
      const snap = await getDocs(collection(this.db, 'users', uid, sub)).catch(() => null);
      if (snap) await Promise.all(snap.docs.map((d) => deleteDoc(d.ref)));
    }
    await setDoc(doc(this.db, 'userModeration', uid), { disabled: true, deleted: true, updatedAt: serverTimestamp(), updatedBy: actor.uid }, { merge: true });
    this.usersCache = this.usersCache?.filter((x) => x.uid !== uid) ?? null;
    await this.log(actor, 'user.delete', uid);
  }

  async listTeam() {
    const [m, i] = await Promise.all([getDocs(collection(this.db, 'admins')), getDocs(collection(this.db, 'adminInvites'))]);
    const members: AdminMember[] = m.docs.map((d) => ({ uid: d.id, email: d.data().email ?? '', displayName: d.data().displayName ?? '', role: d.data().role, status: d.data().status ?? 'active', createdAt: toIso(d.data().createdAt), lastSeenAt: d.data().lastSeenAt ? toIso(d.data().lastSeenAt) : undefined }));
    const invites: AdminInvite[] = i.docs.map((d) => ({ email: d.id, role: d.data().role, invitedBy: d.data().invitedBy ?? '', invitedByName: d.data().invitedByName ?? '', createdAt: toIso(d.data().createdAt), expiresAt: toIso(d.data().expiresAt) }));
    return { members, invites };
  }
  async inviteMember(email: string, role: Role, actor: AdminMember) {
    const e = email.trim().toLowerCase();
    await setDoc(doc(this.db, 'adminInvites', e), { role, invitedBy: actor.uid, invitedByName: actor.displayName, createdAt: serverTimestamp(), expiresAt: Timestamp.fromMillis(Date.now() + 7 * 864e5) });
    await this.log(actor, 'team.invite', e, role);
  }
  async cancelInvite(email: string, actor: AdminMember) {
    await deleteDoc(doc(this.db, 'adminInvites', email));
    await this.log(actor, 'team.invite.cancel', email);
  }
  async setMemberRole(uid: string, role: Role, actor: AdminMember) {
    if (uid === actor.uid) throw new Error('لا يمكنك تغيير دورك أنت');
    await updateDoc(doc(this.db, 'admins', uid), { role });
    await this.log(actor, 'team.role', uid, role);
  }
  async revokeMember(uid: string, actor: AdminMember) {
    if (uid === actor.uid) throw new Error('لا يمكنك إلغاء وصولك أنت');
    await updateDoc(doc(this.db, 'admins', uid), { status: 'revoked' });
    await this.log(actor, 'team.revoke', uid);
  }

  async listAudit(max = 200) {
    const snap = await getDocs(query(collection(this.db, 'adminAudit'), orderBy('at', 'desc'), limit(max)));
    return snap.docs.map((d) => ({ id: d.id, at: toIso(d.data().at), actorUid: d.data().actorUid, actorName: d.data().actorName, actorRole: d.data().actorRole, action: d.data().action, target: d.data().target ?? undefined, details: d.data().details ?? undefined }));
  }
  async getSettings(): Promise<Settings> {
    const snap = await getDoc(doc(this.db, 'adminSettings', 'general'));
    return { panelName: 'لوحة تحكم جرعة', sessionTimeoutMinutes: 60, requireDeleteConfirmation: true, auditRetentionDays: 90, maintenanceBanner: '', ...(snap.exists() ? snap.data() : {}) } as Settings;
  }
  async saveSettings(s: Settings, actor: AdminMember) {
    await setDoc(doc(this.db, 'adminSettings', 'general'), { ...s, updatedAt: serverTimestamp(), updatedBy: actor.uid });
    await this.log(actor, 'settings.update', undefined, `مهلة الجلسة: ${s.sessionTimeoutMinutes} دقيقة`);
  }
}

