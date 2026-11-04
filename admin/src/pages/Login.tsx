import { useState, type FormEvent } from 'react';
import { useAuth } from '../auth/AuthContext';
import { MOCK_ACCOUNTS } from '../data/mock';
import { fallbackReason } from '../data';
import { TwoFactorRequired } from '../types';
import { IcActivity, IcEye, IcEyeOff, IcGoogle, IcLock, IcMail, IcPill, IcShield, IcUsers } from '../components/Icons';

const ERRORS: Record<string, string> = {
  'auth/invalid-credential': 'البريد أو كلمة المرور غير صحيحة.',
  'auth/user-not-found': 'لا يوجد حساب بهذا البريد.',
  'auth/wrong-password': 'كلمة المرور غير صحيحة.',
  'auth/too-many-requests': 'محاولات كثيرة، حاول لاحقاً.',
  'auth/popup-closed-by-user': 'أُغلقت نافذة Google قبل إتمام الدخول.',
  'auth/unauthorized-domain': 'هذا النطاق غير مصرح به في إعدادات Firebase Auth.',
};

export function Login() {
  const { ds, denied, session, signOut, loading } = useAuth();
  const [email, setEmail] = useState('');
  const [pw, setPw] = useState('');
  const [show, setShow] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  /** الخطوة الثانية: الخادم قبل كلمة المرور وينتظر رمز تطبيق المصادقة. */
  const [twoFactor, setTwoFactor] = useState(false);
  const [code, setCode] = useState('');
  const mock = ds?.mode === 'mock';

  const run = async (fn: () => Promise<void>) => {
    setErr(''); setBusy(true);
    try { await fn(); } catch (e) {
      if (e instanceof TwoFactorRequired) { setTwoFactor(true); setCode(''); return; }
      const code = (e as { code?: string }).code ?? ''; setErr(ERRORS[code] ?? (e as Error).message ?? 'تعذّر تسجيل الدخول');
    } finally { setBusy(false); }
  };
  const submit = (e: FormEvent) => { e.preventDefault(); if (!ds) return; run(() => ds.signInWithEmail(email, pw)); };
  const submitCode = (e: FormEvent) => { e.preventDefault(); if (!ds?.twoFactor) return; run(() => ds.twoFactor!.challenge(code.trim())); };

  if (twoFactor) {
    return (
      <div className="login">
        <section className="login-form" style={{ gridColumn: '1 / -1' }}>
          <form className="card" onSubmit={submitCode} style={{ maxWidth: 420, margin: '0 auto' }}>
            <div className="brand" style={{ marginBottom: 18 }}><div className="brand-logo"><IcShield style={{ width: 22, height: 22 }} /></div><div><h3 style={{ margin: 0 }}>التحقق بخطوتين</h3><small>الخطوة الثانية لحماية حساب الفريق</small></div></div>
            <p className="sub">أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة على هاتفك، أو أحد رموز الاسترداد.</p>
            {err && <div className="alert alert-danger">{err}</div>}
            <div className="field">
              <label htmlFor="code">رمز التحقق</label>
              <div className="input-wrap"><IcLock /><input id="code" className="input" dir="ltr" inputMode="numeric" autoComplete="one-time-code" autoFocus required value={code} onChange={(e) => setCode(e.target.value)} placeholder="123456" /></div>
              <span className="hint">تنتهي مهلة هذه الخطوة بعد 5 دقائق.</span>
            </div>
            <button className="btn btn-success btn-lg btn-block" type="submit" disabled={busy || code.trim().length < 6}>{busy ? 'جارٍ التحقق…' : 'تأكيد الدخول'}</button>
            <button type="button" className="btn btn-text btn-block" style={{ marginTop: 8 }} onClick={() => { setTwoFactor(false); setErr(''); }}>العودة إلى تسجيل الدخول</button>
          </form>
        </section>
      </div>
    );
  }

  return (
    <div className="login">
      <aside className="login-side">
        <div className="brand"><div className="brand-logo"><IcPill style={{ width: 24, height: 24 }} /></div><div><h1>جرعة | Jor'ah</h1><small>لوحة تحكم المطوّر والفريق</small></div></div>
        <div>
          <h2>إدارة المستخدمين والصلاحيات<br />من مكان واحد.</h2>
          <p>لوحة خاصة بفريق جرعة لمتابعة حسابات التطبيق، شركاء الرعاية، والأدوية المسجلة، مع سجل كامل لكل إجراء.</p>
          <ul>
            <li><IcUsers /> إدارة المستخدمين: بحث، تعطيل، حذف بتأكيد</li>
            <li><IcShield /> أدوار: مالك، موظف، متعاون</li>
            <li><IcActivity /> سجل نشاط لكل إجراء</li>
          </ul>
        </div>
        <p style={{ fontSize: 12, opacity: 0.6 }}>🔒 الوصول مقصور على الفريق المصرّح له. البيانات الطبية لا تُعرض إلا للمالك.</p>
      </aside>
      <section className="login-form">
        <div className="card">
          <h3>تسجيل الدخول</h3>
          <p className="sub">ادخل بحساب الفريق المصرّح له للوصول إلى اللوحة</p>

          {denied && session && (
            <div className="alert alert-danger">
              <IcShield />
              <div>
                <b>الحساب <span dir="ltr">{session.email}</span> غير مصرح له بالوصول.</b>
                <div style={{ marginTop: 4 }}>اطلب من المالك إضافتك إلى فريق اللوحة ثم أعد المحاولة. <button className="btn btn-text btn-sm" onClick={signOut}>تسجيل الخروج</button></div>
              </div>
            </div>
          )}
          {err && <div className="alert alert-danger">{err}</div>}
          {mock && fallbackReason && <div className="alert alert-warn">{fallbackReason}</div>}

          <button className="btn btn-ghost btn-lg btn-block" disabled={busy || loading || !ds} onClick={() => ds && run(() => ds.signInWithGoogle())}><IcGoogle /> المتابعة بحساب Google</button>
          <div className="divider">أو بالبريد وكلمة المرور</div>
          <form onSubmit={submit}>
            <div className="field">
              <label htmlFor="email">البريد الإلكتروني</label>
              <div className="input-wrap"><IcMail /><input id="email" className="input" type="email" dir="ltr" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="name@example.com" /></div>
            </div>
            <div className="field">
              <label htmlFor="pw">كلمة المرور</label>
              <div className="input-wrap"><IcLock /><input id="pw" className="input" type={show ? 'text' : 'password'} dir="ltr" autoComplete="current-password" required={!mock} value={pw} onChange={(e) => setPw(e.target.value)} placeholder="••••••••" style={{ paddingInlineEnd: 44 }} />
                <button type="button" className="icon-btn" style={{ position: 'absolute', top: 4, insetInlineEnd: 4 }} onClick={() => setShow((s) => !s)} aria-label="إظهار كلمة المرور">{show ? <IcEyeOff /> : <IcEye />}</button></div>
            </div>
            <button className="btn btn-success btn-lg btn-block" type="submit" disabled={busy || loading || !ds}>{busy ? 'جارٍ الدخول…' : 'تسجيل الدخول'}</button>
          </form>

          {mock && (
            <>
              <div className="divider">حسابات تجريبية (وضع المحاكاة)</div>
              <div className="demo-accounts">
                {MOCK_ACCOUNTS.map((a) => <button key={a.email} className="btn btn-ghost btn-sm" disabled={busy} onClick={() => ds && run(() => ds.signInWithEmail(a.email, 'demo'))}>{a.label}</button>)}
              </div>
              <p className="hint" style={{ textAlign: 'center', marginTop: 10, fontSize: 12, color: 'var(--text-3)' }}>لا خادم ولا مفاتيح Firebase؛ أي كلمة مرور تُقبل مع الحسابات أعلاه.</p>
            </>
          )}
          <p className="privacy">🔒 كل إجراء في اللوحة يُسجَّل باسم منفّذه ووقته.</p>
        </div>
      </section>
    </div>
  );
}
