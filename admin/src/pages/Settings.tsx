import { useEffect, useState, type FormEvent } from 'react';
import { useOutletContext } from 'react-router-dom';
import { useAuth, useMember } from '../auth/AuthContext';
import { PageHeader } from '../components/Layout';
import { Avatar, ConfirmModal, RoleBadge, Spinner, useToast } from '../components/ui';
import { IcCheck, IcInfo, IcRefresh } from '../components/Icons';
import { TwoFactorCard } from '../components/TwoFactorCard';
import { MockDataSource } from '../data/mock';
import { can, type Settings as S } from '../types';

export function Settings() {
  const { ds, member } = useMember();
  const { signOut } = useAuth();
  const { openMenu } = useOutletContext<{ openMenu: () => void }>();
  const toast = useToast();
  const [s, setS] = useState<S | null>(null);
  const [busy, setBusy] = useState(false);
  const [reset, setReset] = useState(false);
  useEffect(() => { ds.getSettings().then(setS); }, [ds]);
  const editable = can.editSettings(member.role);
  const save = async (e: FormEvent) => {
    e.preventDefault(); if (!s) return; setBusy(true);
    try { await ds.saveSettings(s, member); toast('تم حفظ الإعدادات', 'ok'); } catch (err) { toast((err as Error).message, 'err'); } finally { setBusy(false); }
  };
  return (
    <>
      <PageHeader title="الإعدادات" subtitle="إعدادات اللوحة وحسابك" onMenu={openMenu} />
      <div className="grid two">
        <form className="card" onSubmit={save}>
          <div className="card-head"><div><h3>إعدادات اللوحة</h3><p>{editable ? 'تنطبق على كل أعضاء الفريق' : 'للعرض فقط — التعديل للمالك'}</p></div></div>
          {!s ? <Spinner /> : (
            <fieldset disabled={!editable || busy} style={{ border: 0, padding: 0, margin: 0 }}>
              <div className="field"><label>اسم اللوحة</label><input className="input" value={s.panelName} onChange={(e) => setS({ ...s, panelName: e.target.value })} /></div>
              <div className="field"><label>مهلة انتهاء الجلسة (بالدقائق)</label><input className="input" type="number" min={5} max={720} value={s.sessionTimeoutMinutes} onChange={(e) => setS({ ...s, sessionTimeoutMinutes: Number(e.target.value) })} /><span className="hint">يُسجَّل خروج العضو تلقائياً بعد هذه المدة من الخمول.</span></div>
              <div className="field"><label>مدة الاحتفاظ بسجل النشاط (بالأيام)</label><input className="input" type="number" min={30} max={3650} value={s.auditRetentionDays} onChange={(e) => setS({ ...s, auditRetentionDays: Number(e.target.value) })} /></div>
              <div className="field"><label className="switch"><input type="checkbox" checked={s.requireDeleteConfirmation} onChange={(e) => setS({ ...s, requireDeleteConfirmation: e.target.checked })} /> طلب كتابة DELETE قبل حذف أي حساب</label></div>
              <div className="field"><label>رسالة صيانة (تظهر في أعلى اللوحة للفريق)</label><textarea className="textarea" value={s.maintenanceBanner} onChange={(e) => setS({ ...s, maintenanceBanner: e.target.value })} placeholder="اتركها فارغة لإخفائها" /></div>
              {editable && <button className="btn btn-success" type="submit" disabled={busy}><IcCheck /> {busy ? 'جارٍ الحفظ…' : 'حفظ الإعدادات'}</button>}
            </fieldset>
          )}
        </form>
        <div style={{ display: 'grid', gap: 18, alignContent: 'start' }}>
          <div className="card">
            <div className="card-head"><div><h3>حسابك</h3></div></div>
            <div className="cell-user" style={{ marginBottom: 14 }}><Avatar name={member.displayName} /><div><b>{member.displayName}</b><span>{member.email}</span></div></div>
            <p style={{ marginBottom: 14 }}>الدور: <RoleBadge role={member.role} /></p>
            <button className="btn btn-ghost btn-block" onClick={signOut}>تسجيل الخروج</button>
          </div>
          {ds.twoFactor && <TwoFactorCard api={ds.twoFactor} />}
          <div className="card">
            <div className="card-head"><div><h3>الاتصال</h3></div></div>
            <div className={`alert ${ds.mode !== 'mock' ? 'alert-info' : 'alert-warn'}`} style={{ margin: 0 }}>
              <IcInfo />
              <div>{ds.mode === 'api'
                ? <>متصل بخادم اللوحة <b dir="ltr">{import.meta.env.VITE_API_URL}</b> (Laravel + Sanctum).</>
                : ds.mode === 'firebase'
                ? <>متصل بمشروع Firebase <b dir="ltr">{import.meta.env.VITE_FIREBASE_PROJECT_ID}</b>.</>
                : <>وضع المحاكاة: لا خادم Laravel ولا مفاتيح Firebase. اضبط <span className="mono">VITE_API_URL</span> في <span className="mono">admin/.env.local</span> وشغّل <span className="mono">admin-api</span> (انظر README). البيانات المعروضة تجريبية ومجهولة وتُحفظ في متصفحك فقط.</>}</div>
            </div>
            {ds.mode === 'mock' && <button className="btn btn-ghost btn-block" style={{ marginTop: 12 }} onClick={() => setReset(true)}><IcRefresh /> إعادة توليد البيانات التجريبية</button>}
          </div>
        </div>
      </div>
      <ConfirmModal open={reset} onClose={() => setReset(false)} title="إعادة توليد البيانات التجريبية" confirmLabel="إعادة التوليد"
        message="ستُحذف كل التعديلات التجريبية (تعطيل/حذف/دعوات) وتعود البيانات إلى حالتها الأولى."
        onConfirm={async () => { (ds as MockDataSource).resetDemoData(); toast('أُعيد توليد البيانات', 'ok'); setTimeout(() => location.reload(), 400); }} />
    </>
  );
}
