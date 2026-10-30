import { useEffect, useState } from 'react';
import { Link, useOutletContext } from 'react-router-dom';
import { useMember } from '../auth/AuthContext';
import { PageHeader } from '../components/Layout';
import { Spinner, fmtNum, relTime } from '../components/ui';
import { IcHeart, IcPill, IcPulse, IcUsers, IcBan, IcUserPlus, IcActivity } from '../components/Icons';
import { can, type AuditEntry, type Stats } from '../types';
import { ACTION_META } from './Activity';

export function Dashboard() {
  const { ds, member } = useMember();
  const { openMenu } = useOutletContext<{ openMenu: () => void }>();
  const [stats, setStats] = useState<Stats | null>(null);
  const [audit, setAudit] = useState<AuditEntry[]>([]);
  useEffect(() => {
    ds.getStats().then(setStats);
    if (can.viewAudit(member.role)) ds.listAudit(6).then(setAudit);
  }, [ds, member.role]);

  const now = new Intl.DateTimeFormat('ar-SA-u-ca-gregory-nu-latn', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(new Date());
  if (!stats) return <><PageHeader title={`مرحباً، ${member.displayName} 👋`} subtitle={now} onMenu={openMenu} /><Spinner /></>;

  const max = Math.max(...stats.weeklyActive.map((d) => d.count), 1);
  const total = stats.platforms.ios + stats.platforms.android || 1;
  const iosPct = Math.round((stats.platforms.ios / total) * 100);
  const circ = 2 * Math.PI * 45;

  return (
    <>
      <PageHeader title={`مرحباً، ${member.displayName} 👋`} subtitle={now} onMenu={openMenu} />
      <div className="grid kpis section">
        <Kpi icon={<IcUsers />} tint="tint-primary" value={stats.totalUsers} label="إجمالي المستخدمين" sub={`+${stats.newThisWeek} هذا الأسبوع`} />
        <Kpi icon={<IcPulse />} tint="tint-success" value={stats.activeUsers} label="النشطون (7 أيام)" sub={`${Math.round((stats.activeUsers / (stats.totalUsers || 1)) * 100)}% من الإجمالي`} />
        <Kpi icon={<IcHeart />} tint="tint-warn" value={stats.caregivers} label="شركاء الرعاية" sub="حسابات مرافِقة" />
        <Kpi icon={<IcPill />} tint="tint-danger" value={stats.medications} label="الأدوية المسجلة" sub={`${stats.disabledUsers} حساب معطّل`} />
      </div>
      <div className="grid two section">
        <div className="card">
          <div className="card-head"><div><h3>النشاط اليومي</h3><p>عدد المستخدمين النشطين خلال آخر 7 أيام</p></div></div>
          <div className="bars">
            {stats.weeklyActive.map((d) => (
              <div className="bar" key={d.day} title={`${d.day}: ${d.count}`}><b>{d.count}</b><i style={{ height: `${(d.count / max) * 100}%` }} /><span>{d.day}</span></div>
            ))}
          </div>
        </div>
        <div className="card">
          <div className="card-head"><div><h3>المنصات</h3><p>توزيع المستخدمين حسب النظام</p></div></div>
          <div className="donut">
            <svg viewBox="0 0 120 120">
              <circle cx="60" cy="60" r="45" fill="none" stroke="#2D8A6B" strokeWidth="16" />
              <circle cx="60" cy="60" r="45" fill="none" stroke="#0E3A5A" strokeWidth="16" strokeDasharray={`${(iosPct / 100) * circ} ${circ}`} transform="rotate(-90 60 60)" />
              <text x="60" y="58" textAnchor="middle" fontSize="18" fontWeight="800" fill="#0E3A5A" fontFamily="Cairo">{iosPct}%</text>
              <text x="60" y="74" textAnchor="middle" fontSize="10" fill="#4A6276" fontFamily="Cairo">iOS</text>
            </svg>
            <div className="legend">
              <div><i style={{ background: '#0E3A5A' }} />iOS — <b>{fmtNum(stats.platforms.ios)}</b></div>
              <div><i style={{ background: '#2D8A6B' }} />Android — <b>{fmtNum(stats.platforms.android)}</b></div>
            </div>
          </div>
          <div style={{ marginTop: 18, display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <Link to="/users" className="btn btn-primary btn-sm"><IcUsers /> إدارة المستخدمين</Link>
            {can.manageTeam(member.role) && <Link to="/team" className="btn btn-ghost btn-sm"><IcUserPlus /> دعوة عضو</Link>}
          </div>
        </div>
      </div>
      {can.viewAudit(member.role) && (
        <div className="card section">
          <div className="card-head"><div><h3>آخر النشاطات</h3><p>أحدث الإجراءات التي نفذها الفريق</p></div><Link to="/activity" className="btn btn-text btn-sm"><IcActivity /> السجل الكامل</Link></div>
          <div className="timeline">
            {audit.map((a) => { const m = ACTION_META[a.action]; return (
              <div className="item" key={a.id}><div className={`ico ${m.tint}`}>{m.icon}</div><div><b>{a.actorName} — {m.label}</b><p>{a.details ?? a.target ?? ''}</p></div><time>{relTime(a.at)}</time></div>
            ); })}
            {audit.length === 0 && <div className="empty"><IcBan />لا توجد نشاطات بعد</div>}
          </div>
        </div>
      )}
    </>
  );
}

function Kpi({ icon, tint, value, label, sub }: { icon: React.ReactNode; tint: string; value: number; label: string; sub: string }) {
  return <div className="card kpi"><div className={`ico ${tint}`}>{icon}</div><div><div className="val">{fmtNum(value)}</div><div className="lbl">{label}</div><div className="sub">{sub}</div></div></div>;
}
