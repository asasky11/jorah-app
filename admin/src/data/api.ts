import {
  TwoFactorRequired,
  type AdminInvite, type AdminMember, type AppUser, type AuditEntry, type DataSource, type Role, type SessionUser, type Settings, type Stats,
  type TwoFactorApi, type UserMedicalDetail, type UserQuery, type UserStatus,
} from '../types';

/**
 * مصدر بيانات خلفية Laravel (admin-api/) عبر جلسات Sanctum SPA:
 * كوكي HttpOnly + رمز CSRF (XSRF-TOKEN) يُرسل في رأس X-XSRF-TOKEN.
 */
export class ApiError extends Error {
  status: number;
  errors?: Record<string, string[]>;
  constructor(message: string, status: number, errors?: Record<string, string[]>) { super(message); this.status = status; this.errors = errors; }
}

const readCookie = (name: string) => document.cookie.split('; ').find((c) => c.startsWith(name + '='))?.split('=').slice(1).join('=') ?? '';

export class ApiDataSource implements DataSource {
  readonly mode = 'api' as const;
  private listeners = new Set<(u: SessionUser | null) => void>();
  private session: SessionUser | null = null;
  private member: AdminMember | null = null;
  private booted = false;

  private readonly base: string;
  constructor(base: string) { this.base = base; }

  private async csrf() {
    if (!readCookie('XSRF-TOKEN')) await fetch(`${this.base}/sanctum/csrf-cookie`, { credentials: 'include' });
  }

  private async req<T>(method: string, path: string, body?: unknown): Promise<T> {
    if (method !== 'GET') await this.csrf();
    const res = await fetch(`${this.base}/api${path}`, {
      method, credentials: 'include',
      headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'X-Requested-With': 'XMLHttpRequest', 'X-XSRF-TOKEN': decodeURIComponent(readCookie('XSRF-TOKEN')) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const data = res.status === 204 ? null : await res.json().catch(() => null);
    // 202: نجحت كلمة المرور أو Google، والخادم ينتظر رمز التحقق بخطوتين.
    if (res.status === 202 && data?.twoFactor) throw new TwoFactorRequired();
    if (!res.ok) {
      if (res.status === 401 && this.session) this.setSession(null);
      const msg = res.status === 429 ? 'محاولات كثيرة، انتظر دقيقة ثم أعد المحاولة.'
        : (data?.errors && Object.values<string[]>(data.errors)[0]?.[0]) || data?.message || `خطأ ${res.status}`;
      throw new ApiError(msg, res.status, data?.errors);
    }
    return data as T;
  }

  private setSession(u: SessionUser | null, m: AdminMember | null = null) {
    this.session = u; this.member = m;
    this.listeners.forEach((l) => l(u));
  }
  private toSession(m: AdminMember): SessionUser { return { uid: m.uid, email: m.email, displayName: m.displayName }; }

  onAuthChange(cb: (u: SessionUser | null) => void) {
    this.listeners.add(cb);
    if (this.booted) queueMicrotask(() => cb(this.session));
    else {
      this.booted = true;
      this.req<{ member: AdminMember }>('GET', '/auth/me').then((r) => this.setSession(this.toSession(r.member), r.member)).catch(() => this.setSession(null));
    }
    return () => { this.listeners.delete(cb); };
  }

  async signInWithEmail(email: string, password: string) {
    const r = await this.req<{ member: AdminMember }>('POST', '/auth/login', { email, password });
    this.setSession(this.toSession(r.member), r.member);
  }

  /** Google: يحتاج Firebase Web SDK لجلب ID token ثم يُرسل للخادم للتحقق. */
  async signInWithGoogle() {
    const { firebaseConfig, isFirebaseConfigured } = await import('./firebase');
    if (!isFirebaseConfigured) throw new Error('تسجيل الدخول عبر Google يحتاج مفاتيح Firebase للويب (انظر admin/.env.example).');
    const { initializeApp, getApps } = await import('firebase/app');
    const { GoogleAuthProvider, getAuth, signInWithPopup, signOut } = await import('firebase/auth');
    const app = getApps()[0] ?? initializeApp(firebaseConfig);
    const auth = getAuth(app);
    const cred = await signInWithPopup(auth, new GoogleAuthProvider());
    const idToken = await cred.user.getIdToken();
    await signOut(auth).catch(() => {});
    const r = await this.req<{ member: AdminMember }>('POST', '/auth/firebase', { idToken });
    this.setSession(this.toSession(r.member), r.member);
  }

  async signOut() { await this.req('POST', '/auth/logout').catch(() => {}); this.setSession(null); }

  readonly twoFactor: TwoFactorApi = {
    status: () => this.req('GET', '/auth/two-factor'),
    setup: () => this.req('POST', '/auth/two-factor/setup'),
    confirm: async (code) => {
      const r = await this.req<{ recoveryCodes: string[] }>('POST', '/auth/two-factor/confirm', { code });
      if (this.member) this.member = { ...this.member, twoFactorEnabled: true };
      return r.recoveryCodes;
    },
    disable: async (code) => {
      await this.req('DELETE', '/auth/two-factor', { code });
      if (this.member) this.member = { ...this.member, twoFactorEnabled: false };
    },
    challenge: async (code) => {
      const r = await this.req<{ member: AdminMember }>('POST', '/auth/two-factor/challenge', { code });
      this.setSession(this.toSession(r.member), r.member);
    },
  };

  async resolveMembership(user: SessionUser) {
    if (this.member && this.member.uid === user.uid) return this.member;
    const r = await this.req<{ member: AdminMember }>('GET', '/auth/me').catch(() => null);
    this.member = r?.member ?? null;
    return this.member;
  }

  getStats() { return this.req<Stats>('GET', '/stats'); }

  async listUsers(q: UserQuery) {
    const p = new URLSearchParams();
    if (q.search) p.set('search', q.search);
    for (const k of ['status', 'kind', 'platform'] as const) if (q[k] && q[k] !== 'all') p.set(k, q[k]!);
    p.set('perPage', '200');
    const r = await this.req<{ data: AppUser[] }>('GET', `/users?${p}`);
    return r.data;
  }
  async getUser(uid: string) { return (await this.req<{ data: AppUser }>('GET', `/users/${encodeURIComponent(uid)}`)).data; }
  async getUserMedical(uid: string) {
    const r = await this.req<{ medical: UserMedicalDetail | null }>('GET', `/users/${encodeURIComponent(uid)}/medical`);
    return r.medical;
  }
  async setUserStatus(uid: string, status: UserStatus) { await this.req('PATCH', `/users/${encodeURIComponent(uid)}/status`, { status }); }
  async deleteUser(uid: string) { await this.req('DELETE', `/users/${encodeURIComponent(uid)}`, { confirm: 'DELETE' }); }

  listTeam() { return this.req<{ members: AdminMember[]; invites: (AdminInvite & { id: string })[] }>('GET', '/team'); }
  async inviteMember(email: string, role: Role) { await this.req('POST', '/team/invites', { email, role }); }
  async cancelInvite(email: string) {
    const t = await this.listTeam();
    const inv = t.invites.find((i) => i.email === email);
    if (inv) await this.req('DELETE', `/team/invites/${inv.id}`);
  }
  async setMemberRole(uid: string, role: Role) { await this.req('PATCH', `/team/members/${uid}/role`, { role }); }
  async revokeMember(uid: string) { await this.req('DELETE', `/team/members/${uid}`); }

  async listAudit(limit = 200) { return (await this.req<{ data: AuditEntry[] }>('GET', `/activity?limit=${limit}`)).data; }
  getSettings() { return this.req<Settings>('GET', '/settings'); }
  async saveSettings(s: Settings) { await this.req('PUT', '/settings', s); }
}

/** يتحقق من أن الخادم يعمل (مسار /up في Laravel) خلال مهلة قصيرة. */
export async function apiIsReachable(base: string): Promise<boolean> {
  try {
    const ctrl = new AbortController(); const t = setTimeout(() => ctrl.abort(), 2500);
    const res = await fetch(`${base}/up`, { signal: ctrl.signal, credentials: 'include' });
    clearTimeout(t);
    return res.ok;
  } catch { return false; }
}
