import type {
  AdminInvite, AdminMember, AppUser, AuditEntry, DataSource, Role, SessionUser,
  Settings, Stats, UserMedicalDetail, UserQuery, UserStatus,
} from '../types';

const STORAGE_KEY = 'jorah-admin-mock-v1';
const SESSION_KEY = 'jorah-admin-mock-session';

interface MockState {
  users: AppUser[];
  medical: Record<string, UserMedicalDetail>;
  members: AdminMember[];
  invites: AdminInvite[];
  audit: AuditEntry[];
  settings: Settings;
}

// ---------- مولّد بيانات تجريبية مجهولة (حتمي) ----------
function rng(seed: number) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 0xffffffff;
  };
}

const MED_NAMES = ['ميتفورمين', 'أملوديبين', 'أتورفاستاتين', 'ليفوثيروكسين', 'أوميبرازول', 'أسبرين', 'دونيبيزيل', 'ميمانتين', 'لوسارتان', 'فيتامين د'];
const DOSES = ['500 ملغ', '5 ملغ', '20 ملغ', '50 مكغ', '40 ملغ', '81 ملغ', '10 ملغ', '1000 وحدة'];
const SCHEDULES = ['مرة يومياً — صباحاً', 'مرتين يومياً', 'مرة يومياً — مساءً', 'كل 8 ساعات', 'أسبوعياً'];
const CONDITIONS = ['سكري النوع الثاني', 'ارتفاع ضغط الدم', 'قصور الغدة الدرقية', 'الزهايمر المبكر', 'ارتفاع الكوليسترول', 'ربو'];
const CLINICS = ['عيادة الباطنية — مستشفى الملك فهد', 'مركز الرعاية الأولية', 'عيادة الأعصاب', 'مختبر التحاليل'];

function iso(d: Date) { return d.toISOString(); }
function daysAgo(n: number, hours = 0) {
  const d = new Date(); d.setDate(d.getDate() - n); d.setHours(d.getHours() - hours); return d;
}

function seed(): MockState {
  const r = rng(20261030);
  const users: AppUser[] = [];
  const medical: Record<string, UserMedicalDetail> = {};
  const total = 148;
  for (let i = 1; i <= total; i++) {
    const uid = `u_${(100000 + i).toString(36)}`;
    const kindRoll = r();
    const kind = kindRoll < 0.6 ? 'patient' : kindRoll < 0.9 ? 'caregiver' : 'both';
    const created = daysAgo(Math.floor(r() * 180));
    const lastActive = new Date(Math.max(created.getTime(), daysAgo(Math.floor(r() * r() * 40), Math.floor(r() * 24)).getTime()));
    const medCount = kind === 'caregiver' ? 0 : 1 + Math.floor(r() * 6);
    const meds = Array.from({ length: medCount }, () => ({
      name: MED_NAMES[Math.floor(r() * MED_NAMES.length)],
      dose: DOSES[Math.floor(r() * DOSES.length)],
      schedule: SCHEDULES[Math.floor(r() * SCHEDULES.length)],
      stock: Math.floor(r() * 60),
    }));
    users.push({
      uid,
      displayName: `مستخدم #${i.toString().padStart(3, '0')}`,
      email: `user${i.toString().padStart(3, '0')}@example.test`,
      kind,
      status: r() < 0.06 ? 'disabled' : 'active',
      platform: r() < 0.65 ? 'ios' : 'android',
      alzheimerMode: kind !== 'caregiver' && r() < 0.22,
      createdAt: iso(created),
      lastActiveAt: iso(lastActive),
      medicationCount: medCount,
      caregiverCount: kind === 'caregiver' ? 0 : Math.floor(r() * 3),
      adherence: Math.round(55 + r() * 45),
    });
    medical[uid] = {
      medications: meds,
      conditions: Array.from({ length: Math.floor(r() * 3) }, () => CONDITIONS[Math.floor(r() * CONDITIONS.length)]).filter((c, i, a) => a.indexOf(c) === i),
      nextAppointment: r() < 0.6 ? { clinic: CLINICS[Math.floor(r() * CLINICS.length)], date: iso(daysAgo(-Math.floor(r() * 20))) } : undefined,
      lastDoses: meds.slice(0, 3).flatMap((m) => [0, 1, 2].map((d) => ({ name: m.name, at: iso(daysAgo(d, 8)), taken: r() < 0.8 }))),
    };
  }
  users.sort((a, b) => b.lastActiveAt.localeCompare(a.lastActiveAt));

  const members: AdminMember[] = [
    { uid: 'owner_dev', email: 'owner@jorah.test', displayName: 'المطوّر (المالك)', role: 'owner', status: 'active', createdAt: iso(daysAgo(200)), lastSeenAt: iso(daysAgo(0)) },
    { uid: 'staff_01', email: 'staff@jorah.test', displayName: 'موظف الدعم', role: 'staff', status: 'active', createdAt: iso(daysAgo(90)), lastSeenAt: iso(daysAgo(1)) },
    { uid: 'collab_01', email: 'collab@jorah.test', displayName: 'متعاون خارجي', role: 'collaborator', status: 'active', createdAt: iso(daysAgo(30)), lastSeenAt: iso(daysAgo(6)) },
    { uid: 'staff_02', email: 'old-staff@jorah.test', displayName: 'موظف سابق', role: 'staff', status: 'revoked', createdAt: iso(daysAgo(150)), lastSeenAt: iso(daysAgo(60)) },
  ];
  const invites: AdminInvite[] = [
    { email: 'new.member@jorah.test', role: 'collaborator', invitedBy: 'owner_dev', invitedByName: 'المطوّر (المالك)', createdAt: iso(daysAgo(2)), expiresAt: iso(daysAgo(-5)) },
  ];
  const audit: AuditEntry[] = [
    { id: 'a1', at: iso(daysAgo(0, 2)), actorUid: 'owner_dev', actorName: 'المطوّر (المالك)', actorRole: 'owner', action: 'auth.login' },
    { id: 'a2', at: iso(daysAgo(1, 3)), actorUid: 'staff_01', actorName: 'موظف الدعم', actorRole: 'staff', action: 'user.disable', target: users[7].uid, details: users[7].displayName },
    { id: 'a3', at: iso(daysAgo(2, 1)), actorUid: 'owner_dev', actorName: 'المطوّر (المالك)', actorRole: 'owner', action: 'team.invite', target: 'new.member@jorah.test', details: 'متعاون' },
    { id: 'a4', at: iso(daysAgo(3, 5)), actorUid: 'staff_01', actorName: 'موظف الدعم', actorRole: 'staff', action: 'user.enable', target: users[12].uid, details: users[12].displayName },
    { id: 'a5', at: iso(daysAgo(6, 4)), actorUid: 'owner_dev', actorName: 'المطوّر (المالك)', actorRole: 'owner', action: 'team.revoke', target: 'staff_02', details: 'موظف سابق' },
    { id: 'a6', at: iso(daysAgo(9, 2)), actorUid: 'owner_dev', actorName: 'المطوّر (المالك)', actorRole: 'owner', action: 'settings.update', details: 'مهلة الجلسة: 60 دقيقة' },
  ];
  return {
    users, medical, members, invites, audit,
    settings: { panelName: 'لوحة تحكم جرعة', sessionTimeoutMinutes: 60, requireDeleteConfirmation: true, auditRetentionDays: 90, maintenanceBanner: '' },
  };
}

function load(): MockState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) return JSON.parse(raw) as MockState;
  } catch { /* ignore */ }
  const s = seed();
  persist(s);
  return s;
}
function persist(s: MockState) {
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(s)); } catch { /* ignore */ }
}

const delay = (ms = 180) => new Promise((res) => setTimeout(res, ms));

/** حسابات تجريبية لتسجيل الدخول في وضع المحاكاة (أي كلمة مرور تُقبل). */
export const MOCK_ACCOUNTS: { email: string; label: string; role: Role }[] = [
  { email: 'owner@jorah.test', label: 'المالك', role: 'owner' },
  { email: 'staff@jorah.test', label: 'موظف', role: 'staff' },
  { email: 'collab@jorah.test', label: 'متعاون', role: 'collaborator' },
];

export class MockDataSource implements DataSource {
  readonly mode = 'mock' as const;
  private state: MockState = load();
  private listeners = new Set<(u: SessionUser | null) => void>();
  private session: SessionUser | null = (() => {
    try { const raw = sessionStorage.getItem(SESSION_KEY); return raw ? (JSON.parse(raw) as SessionUser) : null; } catch { return null; }
  })();

  private setSession(u: SessionUser | null) {
    this.session = u;
    try { u ? sessionStorage.setItem(SESSION_KEY, JSON.stringify(u)) : sessionStorage.removeItem(SESSION_KEY); } catch { /* ignore */ }
    this.listeners.forEach((l) => l(u));
  }
  private log(actor: AdminMember, action: AuditEntry['action'], target?: string, details?: string) {
    this.state.audit.unshift({ id: `a_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`, at: iso(new Date()), actorUid: actor.uid, actorName: actor.displayName, actorRole: actor.role, action, target, details });
    persist(this.state);
  }

  resetDemoData() { this.state = seed(); persist(this.state); }

  onAuthChange(cb: (u: SessionUser | null) => void) {
    this.listeners.add(cb);
    queueMicrotask(() => cb(this.session));
    return () => { this.listeners.delete(cb); };
  }
  async signInWithGoogle() {
    await delay(400);
    this.setSession({ uid: 'owner_dev', email: 'owner@jorah.test', displayName: 'المطوّر (المالك)' });
  }
  async signInWithEmail(email: string) {
    await delay(400);
    const e = email.trim().toLowerCase();
    const member = this.state.members.find((m) => m.email === e);
    if (!member) {
      // مستخدم مسجّل لكن غير مصرح له: نسمح بالدخول ليُرفض لاحقاً في resolveMembership
      this.setSession({ uid: `anon_${e}`, email: e, displayName: e });
      return;
    }
    this.setSession({ uid: member.uid, email: member.email, displayName: member.displayName });
  }
  async signOut() { await delay(100); this.setSession(null); }
  async resolveMembership(user: SessionUser) {
    await delay(150);
    const m = this.state.members.find((x) => x.uid === user.uid && x.status === 'active') ?? null;
    if (m) { m.lastSeenAt = iso(new Date()); this.log(m, 'auth.login'); }
    return m;
  }

  async getStats(): Promise<Stats> {
    await delay();
    const u = this.state.users;
    const since7 = daysAgo(7).getTime();
    const days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
    const today = new Date().getDay(); // 0=الأحد
    const weekly = Array.from({ length: 7 }, (_, i) => {
      const offset = 6 - i;
      const dayStart = daysAgo(offset); dayStart.setHours(0, 0, 0, 0);
      const dayEnd = new Date(dayStart); dayEnd.setDate(dayEnd.getDate() + 1);
      const jsDay = (today - offset + 14) % 7; // 0=الأحد
      const label = days[(jsDay + 1) % 7];
      const count = u.filter((x) => { const t = new Date(x.lastActiveAt).getTime(); return t >= dayStart.getTime() && t < dayEnd.getTime(); }).length;
      return { day: label, count: count + 20 + Math.round(Math.sin(i) * 6) };
    });
    return {
      totalUsers: u.length,
      activeUsers: u.filter((x) => new Date(x.lastActiveAt).getTime() >= since7 && x.status === 'active').length,
      caregivers: u.filter((x) => x.kind !== 'patient').length,
      medications: u.reduce((a, x) => a + x.medicationCount, 0),
      newThisWeek: u.filter((x) => new Date(x.createdAt).getTime() >= since7).length,
      disabledUsers: u.filter((x) => x.status === 'disabled').length,
      weeklyActive: weekly,
      platforms: { ios: u.filter((x) => x.platform === 'ios').length, android: u.filter((x) => x.platform === 'android').length },
    };
  }

  async listUsers(q: UserQuery) {
    await delay();
    const s = (q.search ?? '').trim().toLowerCase();
    return this.state.users.filter((u) =>
      (!s || u.displayName.toLowerCase().includes(s) || u.email.includes(s) || u.uid.includes(s))
      && (!q.status || q.status === 'all' || u.status === q.status)
      && (!q.kind || q.kind === 'all' || u.kind === q.kind)
      && (!q.platform || q.platform === 'all' || u.platform === q.platform));
  }
  async getUser(uid: string) { await delay(80); return this.state.users.find((u) => u.uid === uid) ?? null; }
  async getUserMedical(uid: string) { await delay(120); return this.state.medical[uid] ?? null; }
  async setUserStatus(uid: string, status: UserStatus, actor: AdminMember) {
    await delay();
    const u = this.state.users.find((x) => x.uid === uid); if (!u) throw new Error('المستخدم غير موجود');
    u.status = status;
    this.log(actor, status === 'disabled' ? 'user.disable' : 'user.enable', uid, u.displayName);
  }
  async deleteUser(uid: string, actor: AdminMember) {
    await delay();
    const u = this.state.users.find((x) => x.uid === uid); if (!u) throw new Error('المستخدم غير موجود');
    this.state.users = this.state.users.filter((x) => x.uid !== uid);
    delete this.state.medical[uid];
    this.log(actor, 'user.delete', uid, u.displayName);
  }

  async listTeam() { await delay(); return { members: [...this.state.members], invites: [...this.state.invites] }; }
  async inviteMember(email: string, role: Role, actor: AdminMember) {
    await delay();
    const e = email.trim().toLowerCase();
    if (this.state.members.some((m) => m.email === e && m.status === 'active')) throw new Error('هذا البريد عضو بالفعل في الفريق');
    this.state.invites = this.state.invites.filter((i) => i.email !== e);
    this.state.invites.unshift({ email: e, role, invitedBy: actor.uid, invitedByName: actor.displayName, createdAt: iso(new Date()), expiresAt: iso(daysAgo(-7)) });
    this.log(actor, 'team.invite', e, role);
  }
  async cancelInvite(email: string, actor: AdminMember) {
    await delay();
    this.state.invites = this.state.invites.filter((i) => i.email !== email);
    this.log(actor, 'team.invite.cancel', email);
  }
  async setMemberRole(uid: string, role: Role, actor: AdminMember) {
    await delay();
    const m = this.state.members.find((x) => x.uid === uid); if (!m) throw new Error('العضو غير موجود');
    if (m.uid === actor.uid) throw new Error('لا يمكنك تغيير دورك أنت');
    m.role = role;
    this.log(actor, 'team.role', uid, `${m.displayName} → ${role}`);
  }
  async revokeMember(uid: string, actor: AdminMember) {
    await delay();
    const m = this.state.members.find((x) => x.uid === uid); if (!m) throw new Error('العضو غير موجود');
    if (m.uid === actor.uid) throw new Error('لا يمكنك إلغاء وصولك أنت');
    m.status = 'revoked';
    this.log(actor, 'team.revoke', uid, m.displayName);
  }

  async listAudit(limit = 200) { await delay(); return this.state.audit.slice(0, limit); }
  async getSettings() { await delay(80); return { ...this.state.settings }; }
  async saveSettings(s: Settings, actor: AdminMember) {
    await delay();
    this.state.settings = { ...s };
    this.log(actor, 'settings.update', undefined, `مهلة الجلسة: ${s.sessionTimeoutMinutes} دقيقة`);
  }
}
