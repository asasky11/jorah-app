import { useCallback, useEffect, useState } from 'react';
import { useOutletContext } from 'react-router-dom';
import { useMember } from '../auth/AuthContext';
import { PageHeader } from '../components/Layout';
import { Avatar, ConfirmModal, Modal, Spinner, fmtDate, fmtDateTime, relTime, useToast } from '../components/ui';
import { IcBan, IcCheck, IcLock, IcPhone, IcRefresh, IcSearch, IcTrash, IcUsers } from '../components/Icons';
import { can, type AppUser, type UserMedicalDetail, type UserQuery } from '../types';

const KIND_LABEL = { patient: 'مريض', caregiver: 'شريك رعاية', both: 'مريض ومرافِق' } as const;

export function Users() {
  const { ds, member } = useMember();
  const { openMenu } = useOutletContext<{ openMenu: () => void }>();
  const toast = useToast();
  const [q, setQ] = useState<UserQuery>({ search: '', status: 'all', kind: 'all', platform: 'all' });
  const [list, setList] = useState<AppUser[] | null>(null);
  const [selected, setSelected] = useState<AppUser | null>(null);
  const [confirm, setConfirm] = useState<{ kind: 'disable' | 'enable' | 'delete'; user: AppUser } | null>(null);

  const reload = useCallback(() => { setList(null); ds.listUsers(q).then(setList); }, [ds, q]);
  useEffect(() => { const t = setTimeout(reload, 150); return () => clearTimeout(t); }, [reload]);

  const manage = can.manageUsers(member.role);
  const doAction = async () => {
    if (!confirm) return;
    try {
      if (confirm.kind === 'delete') await ds.deleteUser(confirm.user.uid, member);
      else await ds.setUserStatus(confirm.user.uid, confirm.kind === 'disable' ? 'disabled' : 'active', member);
      toast(confirm.kind === 'delete' ? 'تم حذف الحساب' : confirm.kind === 'disable' ? 'تم تعطيل الحساب' : 'تم تفعيل الحساب', 'ok');
      setSelected(null); reload();
    } catch (e) { toast((e as Error).message, 'err'); throw e; }
  };

  return (
    <>
      <PageHeader title="المستخدمون" subtitle="حسابات تطبيق جرعة: مرضى وشركاء رعاية" onMenu={openMenu}
        actions={<button className="btn btn-ghost btn-sm" onClick={reload}><IcRefresh /> تحديث</button>} />
      <div className="card">
        <div className="toolbar">
          <div className="input-wrap"><IcSearch /><input className="input" placeholder="بحث بالاسم أو البريد أو المعرّف…" value={q.search} onChange={(e) => setQ({ ...q, search: e.target.value })} /></div>
          <select className="select" value={q.status} onChange={(e) => setQ({ ...q, status: e.target.value as UserQuery['status'] })}><option value="all">كل الحالات</option><option value="active">نشط</option><option value="disabled">معطّل</option></select>
          <select className="select" value={q.kind} onChange={(e) => setQ({ ...q, kind: e.target.value as UserQuery['kind'] })}><option value="all">كل الأنواع</option><option value="patient">مريض</option><option value="caregiver">شريك رعاية</option><option value="both">مريض ومرافِق</option></select>
          <select className="select" value={q.platform} onChange={(e) => setQ({ ...q, platform: e.target.value as UserQuery['platform'] })}><option value="all">كل المنصات</option><option value="ios">iOS</option><option value="android">Android</option></select>
        </div>
        {!list ? <Spinner /> : list.length === 0 ? <div className="empty"><IcUsers />لا يوجد مستخدمون مطابقون</div> : (
          <>
            <p style={{ fontSize: 13, color: 'var(--text-3)', marginBottom: 8 }}>{list.length} مستخدم</p>
            <div className="table-wrap"><table>
              <thead><tr><th>المستخدم</th><th>النوع</th><th>المنصة</th><th>الأدوية</th><th>الالتزام</th><th>آخر نشاط</th><th>الحالة</th>{manage && <th></th>}</tr></thead>
              <tbody>{list.map((u) => (
                <tr key={u.uid} className="clickable" onClick={() => setSelected(u)}>
                  <td><div className="cell-user"><Avatar name={u.displayName} /><div><b>{u.displayName}</b><span>{u.email || u.uid}</span></div></div></td>
                  <td>{KIND_LABEL[u.kind]}{u.alzheimerMode && <span className="badge badge-warn" style={{ marginInlineStart: 6 }}>وضع الزهايمر</span>}</td>
                  <td><span className="badge badge-muted"><IcPhone style={{ width: 14, height: 14 }} />{u.platform === 'ios' ? 'iOS' : 'Android'}</span></td>
                  <td>{u.medicationCount}</td>
                  <td><div style={{ display: 'flex', alignItems: 'center', gap: 8 }}><div className="progress"><i style={{ width: `${u.adherence}%`, background: u.adherence < 70 ? 'var(--danger)' : u.adherence < 85 ? 'var(--warn)' : 'var(--success)' }} /></div><span style={{ fontSize: 12 }}>{u.adherence}%</span></div></td>
                  <td><time title={fmtDateTime(u.lastActiveAt)}>{relTime(u.lastActiveAt)}</time></td>
                  <td>{u.status === 'active' ? <span className="badge badge-success"><i className="dot" />نشط</span> : <span className="badge badge-danger"><i className="dot" />معطّل</span>}</td>
                  {manage && <td onClick={(e) => e.stopPropagation()}><div className="actions">
                    {u.status === 'active' ? <button className="btn btn-ghost btn-sm" onClick={() => setConfirm({ kind: 'disable', user: u })}><IcBan /> تعطيل</button> : <button className="btn btn-success btn-sm" onClick={() => setConfirm({ kind: 'enable', user: u })}><IcCheck /> تفعيل</button>}
                    <button className="icon-btn" style={{ color: 'var(--danger)' }} title="حذف" aria-label="حذف" onClick={() => setConfirm({ kind: 'delete', user: u })}><IcTrash /></button>
                  </div></td>}
                </tr>
              ))}</tbody>
            </table></div>
          </>
        )}
      </div>

      {selected && <UserDetail user={selected} onClose={() => setSelected(null)} onAction={(kind) => setConfirm({ kind, user: selected })} />}

      <ConfirmModal open={!!confirm} onClose={() => setConfirm(null)} onConfirm={doAction}
        title={confirm?.kind === 'delete' ? 'حذف الحساب نهائياً' : confirm?.kind === 'disable' ? 'تعطيل الحساب' : 'تفعيل الحساب'}
        danger={confirm?.kind !== 'enable'} confirmLabel={confirm?.kind === 'delete' ? 'حذف نهائي' : confirm?.kind === 'disable' ? 'تعطيل' : 'تفعيل'}
        requireText={confirm?.kind === 'delete' ? 'DELETE' : undefined}
        message={confirm?.kind === 'delete'
          ? <>سيُحذف حساب <b>{confirm.user.displayName}</b> وجميع بياناته (الأدوية، المواعيد، شركاء الرعاية). <b style={{ color: 'var(--danger)' }}>لا يمكن التراجع عن هذا الإجراء.</b></>
          : confirm?.kind === 'disable'
            ? <>سيُمنع <b>{confirm.user.displayName}</b> من الدخول إلى التطبيق حتى يُعاد تفعيله. بياناته تبقى محفوظة.</>
            : <>سيتمكن <b>{confirm?.user.displayName}</b> من الدخول إلى التطبيق مجدداً.</>} />
    </>
  );
}

function UserDetail({ user, onClose, onAction }: { user: AppUser; onClose: () => void; onAction: (k: 'disable' | 'enable' | 'delete') => void }) {
  const { ds, member } = useMember();
  const [med, setMed] = useState<UserMedicalDetail | null | undefined>(undefined);
  const canMedical = can.viewMedical(member.role);
  useEffect(() => { if (canMedical) ds.getUserMedical(user.uid).then(setMed); }, [ds, user.uid, canMedical]);
  const manage = can.manageUsers(member.role);
  return (
    <Modal open onClose={onClose} title={user.displayName} subtitle={`${KIND_LABEL[user.kind]} · انضم ${fmtDate(user.createdAt)}`} wide
      footer={manage ? <>
        {user.status === 'active' ? <button className="btn btn-warn" onClick={() => onAction('disable')}><IcBan /> تعطيل الحساب</button> : <button className="btn btn-success" onClick={() => onAction('enable')}><IcCheck /> تفعيل الحساب</button>}
        <button className="btn btn-danger" onClick={() => onAction('delete')}><IcTrash /> حذف الحساب</button>
        <button className="btn btn-ghost" onClick={onClose}>إغلاق</button>
      </> : <button className="btn btn-ghost" onClick={onClose}>إغلاق</button>}>
      <dl className="dl" style={{ marginBottom: 20 }}>
        <div><dt>المعرّف</dt><dd className="mono">{user.uid}</dd></div>
        <div><dt>البريد</dt><dd dir="ltr" style={{ textAlign: 'end' }}>{user.email || '—'}</dd></div>
        <div><dt>الحالة</dt><dd>{user.status === 'active' ? 'نشط' : 'معطّل'}</dd></div>
        <div><dt>المنصة</dt><dd>{user.platform === 'ios' ? 'iOS' : 'Android'}</dd></div>
        <div><dt>آخر نشاط</dt><dd>{fmtDateTime(user.lastActiveAt)}</dd></div>
        <div><dt>وضع الزهايمر</dt><dd>{user.alzheimerMode ? 'مفعّل' : 'غير مفعّل'}</dd></div>
        <div><dt>الأدوية المسجلة</dt><dd>{user.medicationCount}</dd></div>
        <div><dt>شركاء الرعاية</dt><dd>{user.caregiverCount}</dd></div>
      </dl>
      <div className="card" style={{ background: '#F3F6F8', boxShadow: 'none' }}>
        <div className="card-head"><div><h3>البيانات الطبية</h3><p>حساسة — تُعرض للمالك فقط</p></div><IcLock /></div>
        {!canMedical ? <div className="alert alert-warn" style={{ margin: 0 }}><IcLock /> ليس لديك صلاحية عرض البيانات الطبية. هذه البيانات متاحة للمالك فقط.</div>
          : med === undefined ? <Spinner /> : !med ? <p style={{ color: 'var(--text-3)' }}>لا توجد بيانات طبية مرفوعة.</p> : (
            <>
              {med.conditions.length > 0 && <div className="chips" style={{ marginBottom: 14 }}>{med.conditions.map((c) => <span key={c} className="badge badge-primary">{c}</span>)}</div>}
              <div className="table-wrap"><table>
                <thead><tr><th>الدواء</th><th>الجرعة</th><th>الجدول</th><th>المخزون</th></tr></thead>
                <tbody>{med.medications.map((m, i) => <tr key={i}><td><b>{m.name}</b></td><td>{m.dose}</td><td>{m.schedule}</td><td>{m.stock < 7 ? <span className="badge badge-danger">{m.stock} متبقٍ</span> : m.stock}</td></tr>)}
                  {med.medications.length === 0 && <tr><td colSpan={4} style={{ color: 'var(--text-3)' }}>لا توجد أدوية</td></tr>}</tbody>
              </table></div>
              {med.nextAppointment && <p style={{ marginTop: 12, fontSize: 14 }}>📅 الموعد القادم: <b>{med.nextAppointment.clinic}</b> — {fmtDateTime(med.nextAppointment.date)}</p>}
            </>
          )}
      </div>
    </Modal>
  );
}
