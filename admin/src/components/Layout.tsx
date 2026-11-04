import { useState } from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext';
import { can, ROLE_LABELS } from '../types';
import { Avatar } from './ui';
import { IcActivity, IcDashboard, IcLogout, IcMenu, IcPill, IcSettings, IcTeam, IcUsers } from './Icons';

export function Layout() {
  const { member, signOut, ds } = useAuth();
  const [open, setOpen] = useState(false);
  if (!member || !ds) return null;
  const links = [
    { to: '/', label: 'لوحة المؤشرات', icon: <IcDashboard />, show: true },
    { to: '/users', label: 'المستخدمون', icon: <IcUsers />, show: true },
    { to: '/team', label: 'فريق اللوحة', icon: <IcTeam />, show: can.manageTeam(member.role) },
    { to: '/activity', label: 'سجل النشاط', icon: <IcActivity />, show: can.viewAudit(member.role) },
    { to: '/settings', label: 'الإعدادات', icon: <IcSettings />, show: true },
  ].filter((l) => l.show);
  return (
    <div className="shell">
      {open && <div className="scrim" onClick={() => setOpen(false)} />}
      <aside className={`sidebar ${open ? 'open' : ''}`}>
        <div className="brand">
          <div className="brand-logo"><IcPill style={{ width: 24, height: 24 }} /></div>
          <div><h1>جرعة | Jor'ah</h1><small>لوحة التحكم</small></div>
        </div>
        <nav className="nav">
          {links.map((l) => <NavLink key={l.to} to={l.to} end={l.to === '/'} onClick={() => setOpen(false)}>{l.icon}{l.label}</NavLink>)}
        </nav>
        <div className="sidebar-footer">
          <Avatar name={member.displayName} />
          <div className="who"><b>{member.displayName}</b><span>{ROLE_LABELS[member.role]}</span></div>
          <button className="icon-btn" onClick={signOut} title="تسجيل الخروج" aria-label="تسجيل الخروج"><IcLogout /></button>
        </div>
      </aside>
      <main className="main">
        <Outlet context={{ openMenu: () => setOpen(true) }} />
      </main>
    </div>
  );
}

export function PageHeader({ title, subtitle, actions, onMenu }: { title: string; subtitle?: string; actions?: React.ReactNode; onMenu?: () => void }) {
  const { ds } = useAuth();
  return (
    <div className="topbar">
      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
        <button className="icon-btn menu-btn" onClick={onMenu} aria-label="القائمة"><IcMenu /></button>
        <div><h2>{title}</h2>{subtitle && <p>{subtitle}</p>}</div>
      </div>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
        {actions}
        <span className={`mode-pill ${ds?.mode !== 'mock' ? 'live' : ''}`}><i className="dot" />{ds?.mode === 'api' ? 'متصل بخادم اللوحة' : ds?.mode === 'firebase' ? 'متصل بـ Firebase' : 'وضع المحاكاة — بيانات تجريبية'}</span>
      </div>
    </div>
  );
}
