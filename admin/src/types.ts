export type Role = 'owner' | 'staff' | 'collaborator';

export const ROLE_LABELS: Record<Role, string> = {
  owner: 'المالك',
  staff: 'موظف',
  collaborator: 'متعاون',
};

export const ROLE_DESCRIPTIONS: Record<Role, string> = {
  owner: 'صلاحيات كاملة: إدارة الفريق والأدوار والبيانات الطبية الحساسة.',
  staff: 'إدارة المستخدمين (تعطيل/تفعيل/حذف) وعرض التقارير وسجل النشاط.',
  collaborator: 'قراءة فقط: المؤشرات وقائمة المستخدمين دون أي تعديل.',
};

export interface AdminMember {
  uid: string;
  email: string;
  displayName: string;
  role: Role;
  status: 'active' | 'revoked';
  createdAt: string; // ISO
  lastSeenAt?: string;
  /** التحقق بخطوتين مفعّل لهذا العضو (API فقط). */
  twoFactorEnabled?: boolean;
}

/** التحقق بخطوتين (TOTP) لعضو اللوحة؛ يتوفر في وضع API فقط. */
export interface TwoFactorApi {
  status(): Promise<{ enabled: boolean; pendingSetup: boolean; recoveryCodesLeft: number }>;
  /** يولّد سراً جديداً ويعيد رابط otpauth لرمز QR. */
  setup(): Promise<{ secret: string; otpauthUri: string }>;
  /** يؤكد الإعداد ويعيد رموز الاسترداد (تُعرض مرة واحدة). */
  confirm(code: string): Promise<string[]>;
  disable(code: string): Promise<void>;
  /** الخطوة الثانية بعد كلمة المرور أو Google. */
  challenge(code: string): Promise<void>;
}

/** يُرمى من signIn* عندما يطلب الخادم رمز التحقق بخطوتين. */
export class TwoFactorRequired extends Error {
  readonly code = 'auth/two-factor-required';
  constructor() { super('أدخل رمز التحقق من تطبيق المصادقة.'); }
}

export interface AdminInvite {
  email: string; // lowercased, doc id
  role: Role;
  invitedBy: string; // uid
  invitedByName: string;
  createdAt: string;
  expiresAt: string;
}

export type UserStatus = 'active' | 'disabled';
export type UserKind = 'patient' | 'caregiver' | 'both';

export interface AppUser {
  uid: string;
  displayName: string; // مجهول في وضع المحاكاة
  email: string;
  kind: UserKind;
  status: UserStatus;
  platform: 'ios' | 'android';
  alzheimerMode: boolean;
  createdAt: string;
  lastActiveAt: string;
  medicationCount: number;
  caregiverCount: number;
  adherence: number; // 0..100
}

/** بيانات طبية حساسة: تُعرض للمالك فقط. */
export interface UserMedicalDetail {
  medications: { name: string; dose: string; schedule: string; stock: number }[];
  conditions: string[];
  nextAppointment?: { clinic: string; date: string };
  lastDoses: { name: string; at: string; taken: boolean }[];
}

export interface AuditEntry {
  id: string;
  at: string;
  actorUid: string;
  actorName: string;
  actorRole: Role;
  action:
    | 'user.disable'
    | 'user.enable'
    | 'user.delete'
    | 'user.view'
    | 'team.invite'
    | 'team.role'
    | 'team.revoke'
    | 'team.invite.cancel'
    | 'auth.login'
    | 'settings.update';
  target?: string;
  details?: string;
}

export interface Stats {
  totalUsers: number;
  activeUsers: number; // نشطون خلال 7 أيام
  caregivers: number;
  medications: number;
  newThisWeek: number;
  disabledUsers: number;
  weeklyActive: { day: string; count: number }[];
  platforms: { ios: number; android: number };
}

export interface Settings {
  panelName: string;
  sessionTimeoutMinutes: number;
  requireDeleteConfirmation: boolean;
  auditRetentionDays: number;
  maintenanceBanner: string;
}

export interface SessionUser {
  uid: string;
  email: string;
  displayName: string;
  photoURL?: string;
}

export interface UserQuery {
  search?: string;
  status?: UserStatus | 'all';
  kind?: UserKind | 'all';
  platform?: 'ios' | 'android' | 'all';
}

export interface DataSource {
  readonly mode: 'mock' | 'firebase' | 'api';
  // auth
  onAuthChange(cb: (user: SessionUser | null) => void): () => void;
  signInWithGoogle(): Promise<void>;
  signInWithEmail(email: string, password: string): Promise<void>;
  signOut(): Promise<void>;
  /** يعيد عضوية الفريق لمستخدم مسجّل الدخول، أو null إن لم يكن مصرحاً له. */
  resolveMembership(user: SessionUser): Promise<AdminMember | null>;
  /** التحقق بخطوتين؛ غير متوفر في وضع المحاكاة أو Firebase المباشر. */
  readonly twoFactor?: TwoFactorApi;
  // stats
  getStats(): Promise<Stats>;
  // users
  listUsers(q: UserQuery): Promise<AppUser[]>;
  getUser(uid: string): Promise<AppUser | null>;
  getUserMedical(uid: string): Promise<UserMedicalDetail | null>;
  setUserStatus(uid: string, status: UserStatus, actor: AdminMember): Promise<void>;
  deleteUser(uid: string, actor: AdminMember): Promise<void>;
  // team
  listTeam(): Promise<{ members: AdminMember[]; invites: AdminInvite[] }>;
  inviteMember(email: string, role: Role, actor: AdminMember): Promise<void>;
  cancelInvite(email: string, actor: AdminMember): Promise<void>;
  setMemberRole(uid: string, role: Role, actor: AdminMember): Promise<void>;
  revokeMember(uid: string, actor: AdminMember): Promise<void>;
  // audit
  listAudit(limit?: number): Promise<AuditEntry[]>;
  // settings
  getSettings(): Promise<Settings>;
  saveSettings(s: Settings, actor: AdminMember): Promise<void>;
}

export const can = {
  manageUsers: (r: Role) => r === 'owner' || r === 'staff',
  deleteUsers: (r: Role) => r === 'owner' || r === 'staff',
  viewMedical: (r: Role) => r === 'owner',
  manageTeam: (r: Role) => r === 'owner',
  viewAudit: (r: Role) => r === 'owner' || r === 'staff',
  editSettings: (r: Role) => r === 'owner',
};
