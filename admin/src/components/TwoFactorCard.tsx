import { useEffect, useState, type FormEvent } from 'react';
import QRCode from 'qrcode';
import type { TwoFactorApi } from '../types';
import { Modal, Spinner, useToast } from './ui';
import { IcCheck, IcShield } from './Icons';

type Status = { enabled: boolean; pendingSetup: boolean; recoveryCodesLeft: number };

/**
 * بطاقة «التحقق بخطوتين» في الإعدادات: تفعيل عبر رمز QR لتطبيق مصادقة (Google Authenticator، Authy…)،
 * عرض رموز الاسترداد مرة واحدة، وتعطيل برمز صحيح. النوافذ تظهر في وسط الشاشة فوق خلفية معتمة.
 */
export function TwoFactorCard({ api }: { api: TwoFactorApi }) {
  const toast = useToast();
  const [status, setStatus] = useState<Status | null>(null);
  const [step, setStep] = useState<'idle' | 'setup' | 'codes' | 'disable'>('idle');
  const [setup, setSetup] = useState<{ secret: string; otpauthUri: string; qr: string } | null>(null);
  const [code, setCode] = useState('');
  const [codes, setCodes] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');

  const load = () => api.status().then(setStatus).catch(() => setStatus({ enabled: false, pendingSetup: false, recoveryCodesLeft: 0 }));
  useEffect(() => { load(); }, [api]); // eslint-disable-line react-hooks/exhaustive-deps

  const begin = async () => {
    setBusy(true); setErr('');
    try {
      const s = await api.setup();
      const qr = await QRCode.toDataURL(s.otpauthUri, { margin: 1, width: 220 });
      setSetup({ ...s, qr }); setCode(''); setStep('setup');
    } catch (e) { toast((e as Error).message, 'err'); } finally { setBusy(false); }
  };
  const confirm = async (e: FormEvent) => {
    e.preventDefault(); setBusy(true); setErr('');
    try { setCodes(await api.confirm(code.trim())); setStep('codes'); await load(); }
    catch (e) { setErr((e as Error).message); } finally { setBusy(false); }
  };
  const disable = async (e: FormEvent) => {
    e.preventDefault(); setBusy(true); setErr('');
    try { await api.disable(code.trim()); setStep('idle'); toast('أُوقف التحقق بخطوتين', 'ok'); await load(); }
    catch (e) { setErr((e as Error).message); } finally { setBusy(false); }
  };
  const cancelSetup = async () => {
    // إلغاء إعداد غير مكتمل لا يحتاج رمزاً.
    try { await api.disable('000000'); } catch { /* الإعداد غير المكتمل يُلغى بلا رمز؛ أي خطأ هنا لا يهم */ }
    setStep('idle'); setSetup(null); await load();
  };

  return (
    <div className="card">
      <div className="card-head"><div><h3>التحقق بخطوتين</h3><p>رمز من تطبيق المصادقة عند كل تسجيل دخول</p></div><IcShield /></div>
      {!status ? <Spinner /> : status.enabled ? (
        <>
          <div className="alert alert-info" style={{ margin: '0 0 12px' }}><IcCheck /><div><b>مفعّل.</b> بقي {status.recoveryCodesLeft} من رموز الاسترداد.</div></div>
          <button className="btn btn-ghost btn-block" onClick={() => { setCode(''); setErr(''); setStep('disable'); }}>إيقاف التحقق بخطوتين</button>
        </>
      ) : (
        <>
          <p style={{ marginBottom: 12 }}>غير مفعّل. يُنصح به للمالك وكل من يملك صلاحية تعديل الحسابات.</p>
          <button className="btn btn-success btn-block" disabled={busy} onClick={begin}>{busy ? 'جارٍ التجهيز…' : 'تفعيل التحقق بخطوتين'}</button>
        </>
      )}

      <Modal open={step === 'setup'} onClose={cancelSetup} title="امسح الرمز بتطبيق المصادقة" subtitle="Google Authenticator أو Authy أو 1Password، ثم أدخل الرمز الظاهر">
        {setup && (
          <form onSubmit={confirm}>
            <div style={{ display: 'grid', placeItems: 'center', gap: 10, marginBottom: 14 }}>
              <img src={setup.qr} alt="رمز QR للتحقق بخطوتين" width={220} height={220} style={{ borderRadius: 12, background: '#fff', padding: 6 }} />
              <div className="hint">أو أدخل المفتاح يدوياً: <span className="mono" dir="ltr" style={{ userSelect: 'all' }}>{setup.secret.match(/.{1,4}/g)?.join(' ')}</span></div>
            </div>
            {err && <div className="alert alert-danger">{err}</div>}
            <div className="field"><label htmlFor="tf-code">الرمز من التطبيق</label><input id="tf-code" className="input" dir="ltr" inputMode="numeric" autoComplete="one-time-code" autoFocus required value={code} onChange={(e) => setCode(e.target.value)} placeholder="123456" /></div>
            <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
              <button type="button" className="btn btn-ghost" onClick={cancelSetup}>إلغاء</button>
              <button type="submit" className="btn btn-success" disabled={busy || code.trim().length < 6}>{busy ? 'جارٍ التأكيد…' : 'تأكيد التفعيل'}</button>
            </div>
          </form>
        )}
      </Modal>

      <Modal open={step === 'codes'} onClose={() => setStep('idle')} title="رموز الاسترداد" subtitle="احفظها في مكان آمن؛ كل رمز يعمل مرة واحدة ولن تظهر مجدداً">
        <div className="mono" dir="ltr" style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8, marginBottom: 14, fontSize: 15 }}>
          {codes.map((c) => <div key={c} style={{ padding: '8px 12px', background: 'var(--bg)', borderRadius: 10, textAlign: 'center' }}>{c}</div>)}
        </div>
        <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
          <button type="button" className="btn btn-ghost" onClick={() => { navigator.clipboard?.writeText(codes.join('\n')).then(() => toast('نُسخت الرموز', 'ok')); }}>نسخ</button>
          <button type="button" className="btn btn-success" onClick={() => setStep('idle')}><IcCheck /> حفظتها</button>
        </div>
      </Modal>

      <Modal open={step === 'disable'} onClose={() => setStep('idle')} title="إيقاف التحقق بخطوتين" subtitle="أدخل رمزاً من التطبيق أو رمز استرداد للتأكيد">
        <form onSubmit={disable}>
          {err && <div className="alert alert-danger">{err}</div>}
          <div className="field"><label htmlFor="tf-off">الرمز</label><input id="tf-off" className="input" dir="ltr" autoComplete="one-time-code" autoFocus required value={code} onChange={(e) => setCode(e.target.value)} placeholder="123456" /></div>
          <div style={{ display: 'flex', gap: 8, justifyContent: 'flex-end' }}>
            <button type="button" className="btn btn-ghost" onClick={() => setStep('idle')}>إلغاء</button>
            <button type="submit" className="btn btn-danger" disabled={busy || code.trim().length < 6}>{busy ? 'جارٍ الإيقاف…' : 'إيقاف'}</button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
