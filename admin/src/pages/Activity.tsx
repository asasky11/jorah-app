import { useEffect, useMemo, useState } from 'react';
import { useOutletContext } from 'react-router-dom';
import { useMember } from '../auth/AuthContext';
import { PageHeader } from '../components/Layout';
import { RoleBadge, Spinner, fmtDateTime, relTime } from '../components/ui';
import { IcActivity, IcBan, IcCheck, IcEye, IcLogin, IcSearch, IcSettings, IcTeam, IcTrash, IcUserPlus, IcX } from '../components/Icons';
import type { AuditEntry } from '../types';

export const ACTION_META: Record<AuditEntry['action'], { label: string; icon: React.ReactNode; tint: string }> = {
  'user.disable': { label: 'عطّل حساب مستخدم', icon: <IcBan />, tint: 'tint-danger' },
  'user.enable': { label: 'فعّل حساب مستخدم', icon: <IcCheck />, tint: 'tint-success' },
  'user.delete': { label: 'حذف حساب مستخدم', icon: <IcTrash />, tint: 'tint-danger' },
  'user.view': { label: 'عرض بيانات طبية', icon: <IcEye />, tint: 'tint-warn' },
  'team.invite': { label: 'دعا عضواً للفريق', icon: <IcUserPlus />, tint: 'tint-primary' },
  'team.role': { label: 'غيّر دور عضو', icon: <IcTeam />, tint: 'tint-warn' },
  'team.revoke': { label: 'ألغى وصول عضو', icon: <IcX />, tint: 'tint-danger' },
  'team.invite.cancel': { label: 'ألغى دعوة', icon: <IcX />, tint: 'tint-warn' },
  'auth.login': { label: 'سجّل الدخول', icon: <IcLogin />, tint: 'tint-primary' },
  'settings.update': { label: 'حدّث الإعدادات', icon: <IcSettings />, tint: 'tint-primary' },
};

export function Activity() {
  const { ds } = useMember();
  const { openMenu } = useOutletContext<{ openMenu: () => void }>();
  const [list, setList] = useState<AuditEntry[] | null>(null);
  const [q, setQ] = useState('');
  const [kind, setKind] = useState('all');
  useEffect(() => { ds.listAudit(300).then(setList); }, [ds]);
  const filtered = useMemo(() => (list ?? []).filter((a) => {
    const s = q.trim().toLowerCase();
    const inText = !s || a.actorName.toLowerCase().includes(s) || (a.details ?? '').toLowerCase().includes(s) || (a.target ?? '').toLowerCase().includes(s);
    const inKind = kind === 'all' || a.action.startsWith(kind);
    return inText && inKind;
  }), [list, q, kind]);
  return (
    <>
      <PageHeader title="سجل النشاط" subtitle="من فعل ماذا ومتى — كل إجراء في اللوحة مسجّل" onMenu={openMenu} />
      <div className="card">
        <div className="toolbar">
          <div className="input-wrap"><IcSearch /><input className="input" placeholder="بحث باسم المنفّذ أو التفاصيل…" value={q} onChange={(e) => setQ(e.target.value)} /></div>
          <select className="select" value={kind} onChange={(e) => setKind(e.target.value)}>
            <option value="all">كل الإجراءات</option><option value="user.">المستخدمون</option><option value="team.">الفريق</option><option value="auth.">تسجيل الدخول</option><option value="settings.">الإعدادات</option>
          </select>
        </div>
        {!list ? <Spinner /> : filtered.length === 0 ? <div className="empty"><IcActivity />لا توجد نتائج</div> : (
          <div className="table-wrap"><table>
            <thead><tr><th>الإجراء</th><th>المنفّذ</th><th>الهدف / التفاصيل</th><th>الوقت</th></tr></thead>
            <tbody>{filtered.map((a) => { const m = ACTION_META[a.action]; return (
              <tr key={a.id}>
                <td><div className="cell-user"><div className={`avatar ${m.tint}`} style={{ borderRadius: 10 }}>{m.icon}</div><b>{m.label}</b></div></td>
                <td><b>{a.actorName}</b> <RoleBadge role={a.actorRole} /></td>
                <td>{a.details ?? ''} {a.target && <span className="mono">{a.target}</span>}</td>
                <td><time title={fmtDateTime(a.at)}>{relTime(a.at)}</time><div style={{ fontSize: 12, color: 'var(--text-3)' }}>{fmtDateTime(a.at)}</div></td>
              </tr>
            ); })}</tbody>
          </table></div>
        )}
      </div>
    </>
  );
}
