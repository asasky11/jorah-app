import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { useOutletContext } from 'react-router-dom';
import { useMember } from '../auth/AuthContext';
import { PageHeader } from '../components/Layout';
import { Avatar, ConfirmModal, Modal, RoleBadge, Spinner, fmtDate, relTime, useToast } from '../components/ui';
import { IcMail, IcTeam, IcUserPlus, IcX } from '../components/Icons';
import { ROLE_DESCRIPTIONS, ROLE_LABELS, type AdminInvite, type AdminMember, type Role } from '../types';

export function Team() {
  const { ds, member } = useMember();
  const { openMenu } = useOutletContext<{ openMenu: () => void }>();
  const toast = useToast();
  const [data, setData] = useState<{ members: AdminMember[]; invites: AdminInvite[] } | null>(null);
  const [invite, setInvite] = useState(false);
  const [roleFor, setRoleFor] = useState<AdminMember | null>(null);
  const [revoke, setRevoke] = useState<AdminMember | null>(null);
  const [cancel, setCancel] = useState<AdminInvite | null>(null);
  const reload = useCallback(() => ds.listTeam().then(setData), [ds]);
  useEffect(() => { reload(); }, [reload]);

  const wrap = (fn: () => Promise<void>, ok: string) => async () => { try { await fn(); toast(ok, 'ok'); reload(); } catch (e) { toast((e as Error).message, 'err'); throw e; } };

  return (
    <>
      <PageHeader title="فريق اللوحة" subtitle="من يملك الوصول إلى هذه اللوحة وبأي دور" onMenu={openMenu}
        actions={<button className="btn btn-primary" onClick={() => setInvite(true)}><IcUserPlus /> دعوة عضو</button>} />
      <div className="grid kpis section" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))' }}>
        {(['owner', 'staff', 'collaborator'] as Role[]).map((r) => <div className="card" key={r}><RoleBadge role={r} /><p style={{ marginTop: 10, fontSize: 14, color: 'var(--text-2)', lineHeight: 1.7 }}>{ROLE_DESCRIPTIONS[r]}</p></div>)}
      </div>
      {!data ? <Spinner /> : (
        <>
          <div className="card section">
            <div className="card-head"><div><h3>الأعضاء</h3><p>{data.members.filter((m) => m.status === 'active').length} عضو نشط</p></div></div>
            <div className="table-wrap"><table>
              <thead><tr><th>العضو</th><th>الدور</th><th>الحالة</th><th>انضم</th><th>آخر ظهور</th><th></th></tr></thead>
              <tbody>{data.members.map((m) => (
                <tr key={m.uid}>
                  <td><div className="cell-user"><Avatar name={m.displayName} /><div><b>{m.displayName}{m.uid === member.uid && <span className="badge badge-muted" style={{ marginInlineStart: 6 }}>أنت</span>}</b><span>{m.email}</span></div></div></td>
                  <td><RoleBadge role={m.role} /></td>
                  <td>{m.status === 'active' ? <span className="badge badge-success"><i className="dot" />نشط</span> : <span className="badge badge-danger"><i className="dot" />ملغى</span>}</td>
                  <td>{fmtDate(m.createdAt)}</td>
                  <td>{m.lastSeenAt ? relTime(m.lastSeenAt) : '—'}</td>
                  <td><div className="actions">{m.uid !== member.uid && m.status === 'active' && <>
                    <button className="btn btn-ghost btn-sm" onClick={() => setRoleFor(m)}>تغيير الدور</button>
                    <button className="btn btn-sm" style={{ background: 'var(--danger-50)', color: 'var(--danger)' }} onClick={() => setRevoke(m)}><IcX /> إلغاء الوصول</button>
                  </>}</div></td>
                </tr>
              ))}</tbody>
            </table></div>
          </div>
          <div className="card section">
            <div className="card-head"><div><h3>الدعوات المعلّقة</h3><p>تُقبل تلقائياً عند أول تسجيل دخول بالبريد المدعو</p></div></div>
            {data.invites.length === 0 ? <div className="empty"><IcMail />لا توجد دعوات معلّقة</div> : (
              <div className="table-wrap"><table>
                <thead><tr><th>البريد</th><th>الدور</th><th>دعاه</th><th>تنتهي</th><th></th></tr></thead>
                <tbody>{data.invites.map((i) => (
                  <tr key={i.email}><td dir="ltr" style={{ textAlign: 'end' }}>{i.email}</td><td><RoleBadge role={i.role} /></td><td>{i.invitedByName}</td><td>{relTime(i.expiresAt)}</td>
                    <td><div className="actions"><button className="btn btn-ghost btn-sm" onClick={() => setCancel(i)}><IcX /> إلغاء الدعوة</button></div></td></tr>
                ))}</tbody>
              </table></div>
            )}
          </div>
        </>
      )}

      <InviteModal open={invite} onClose={() => setInvite(false)} onSubmit={(email, role) => wrap(() => ds.inviteMember(email, role, member), `أُرسلت الدعوة إلى ${email}`)()} />
      {roleFor && <RoleModal m={roleFor} onClose={() => setRoleFor(null)} onSubmit={(role) => wrap(() => ds.setMemberRole(roleFor.uid, role, member), 'تم تغيير الدور')()} />}
      <ConfirmModal open={!!revoke} onClose={() => setRevoke(null)} danger confirmLabel="إلغاء الوصول" title="إلغاء وصول عضو"
        message={<>سيفقد <b>{revoke?.displayName}</b> القدرة على الدخول إلى اللوحة فوراً. يمكنك دعوته مجدداً لاحقاً.</>}
        onConfirm={wrap(() => ds.revokeMember(revoke!.uid, member), 'تم إلغاء الوصول')} />
      <ConfirmModal open={!!cancel} onClose={() => setCancel(null)} danger confirmLabel="إلغاء الدعوة" title="إلغاء دعوة"
        message={<>ستُلغى الدعوة المرسلة إلى <b dir="ltr">{cancel?.email}</b>.</>}
        onConfirm={wrap(() => ds.cancelInvite(cancel!.email, member), 'أُلغيت الدعوة')} />
    </>
  );
}

function RolePicker({ value, onChange, excludeOwner }: { value: Role; onChange: (r: Role) => void; excludeOwner?: boolean }) {
  const roles: Role[] = excludeOwner ? ['staff', 'collaborator'] : ['owner', 'staff', 'collaborator'];
  return (
    <div style={{ display: 'grid', gap: 10 }}>
      {roles.map((r) => (
        <label key={r} style={{ display: 'flex', gap: 12, alignItems: 'flex-start', padding: 14, borderRadius: 14, border: `2px solid ${value === r ? 'var(--success)' : 'var(--border)'}`, cursor: 'pointer', background: value === r ? 'var(--success-50)' : 'transparent' }}>
          <input type="radio" name="role" checked={value === r} onChange={() => onChange(r)} style={{ marginTop: 4, accentColor: 'var(--success)' }} />
          <div><b>{ROLE_LABELS[r]}</b><p style={{ fontSize: 13, color: 'var(--text-2)', marginTop: 2 }}>{ROLE_DESCRIPTIONS[r]}</p></div>
        </label>
      ))}
    </div>
  );
}

function InviteModal({ open, onClose, onSubmit }: { open: boolean; onClose: () => void; onSubmit: (email: string, role: Role) => Promise<void> }) {
  const [email, setEmail] = useState('');
  const [role, setRole] = useState<Role>('staff');
  const [busy, setBusy] = useState(false);
  useEffect(() => { if (open) { setEmail(''); setRole('staff'); } }, [open]);
  const submit = async (e: FormEvent) => { e.preventDefault(); setBusy(true); try { await onSubmit(email, role); onClose(); } catch { /* toast shown */ } finally { setBusy(false); } };
  return (
    <Modal open={open} onClose={onClose} title="دعوة عضو جديد" subtitle="سيُمنح الدور تلقائياً عند أول تسجيل دخول بهذا البريد">
      <form onSubmit={submit}>
        <div className="field"><label htmlFor="inv-email">البريد الإلكتروني</label><div className="input-wrap"><IcMail /><input id="inv-email" className="input" type="email" dir="ltr" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="member@example.com" autoFocus /></div></div>
        <div className="field"><label>الدور</label><RolePicker value={role} onChange={setRole} excludeOwner /></div>
        <div className="modal-foot"><button className="btn btn-primary" type="submit" disabled={busy}><IcUserPlus /> {busy ? 'جارٍ الإرسال…' : 'إرسال الدعوة'}</button><button className="btn btn-ghost" type="button" onClick={onClose}>إلغاء</button></div>
      </form>
    </Modal>
  );
}

function RoleModal({ m, onClose, onSubmit }: { m: AdminMember; onClose: () => void; onSubmit: (r: Role) => Promise<void> }) {
  const [role, setRole] = useState<Role>(m.role);
  const [busy, setBusy] = useState(false);
  return (
    <Modal open onClose={onClose} title={`تغيير دور ${m.displayName}`} subtitle={m.email}
      footer={<><button className="btn btn-primary" disabled={busy || role === m.role} onClick={async () => { setBusy(true); try { await onSubmit(role); onClose(); } catch { /* toast */ } finally { setBusy(false); } }}><IcTeam /> حفظ الدور</button><button className="btn btn-ghost" onClick={onClose}>إلغاء</button></>}>
      <RolePicker value={role} onChange={setRole} />
    </Modal>
  );
}
