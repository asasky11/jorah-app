import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';
import { IcX } from './Icons';
import type { Role } from '../types';
import { ROLE_LABELS } from '../types';

/* ---------- Modal: مركز الشاشة فوق خلفية معتمة (بدون أوراق سفلية) ---------- */
export function Modal({ open, onClose, title, subtitle, children, footer, wide }: {
  open: boolean; onClose: () => void; title: string; subtitle?: string; children: ReactNode; footer?: ReactNode; wide?: boolean;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    window.addEventListener('keydown', onKey);
    const prev = document.body.style.overflow; document.body.style.overflow = 'hidden';
    return () => { window.removeEventListener('keydown', onKey); document.body.style.overflow = prev; };
  }, [open, onClose]);
  if (!open) return null;
  return (
    <div className="modal-backdrop" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className={`modal ${wide ? 'wide' : ''}`} role="dialog" aria-modal="true" aria-label={title}>
        <div className="modal-head">
          <div><h3>{title}</h3>{subtitle && <p>{subtitle}</p>}</div>
          <button className="icon-btn" onClick={onClose} aria-label="إغلاق"><IcX /></button>
        </div>
        {children}
        {footer && <div className="modal-foot">{footer}</div>}
      </div>
    </div>
  );
}

export function ConfirmModal({ open, onClose, onConfirm, title, message, confirmLabel = 'تأكيد', danger, requireText }: {
  open: boolean; onClose: () => void; onConfirm: () => Promise<void> | void; title: string; message: ReactNode; confirmLabel?: string; danger?: boolean; requireText?: string;
}) {
  const [busy, setBusy] = useState(false);
  const [typed, setTyped] = useState('');
  useEffect(() => { if (open) setTyped(''); }, [open]);
  const ok = !requireText || typed.trim() === requireText;
  return (
    <Modal open={open} onClose={onClose} title={title}
      footer={<>
        <button className={`btn ${danger ? 'btn-danger' : 'btn-primary'}`} disabled={busy || !ok} onClick={async () => { setBusy(true); try { await onConfirm(); onClose(); } finally { setBusy(false); } }}>{busy ? 'جارٍ التنفيذ…' : confirmLabel}</button>
        <button className="btn btn-ghost" onClick={onClose} disabled={busy}>إلغاء</button>
      </>}>
      <div style={{ fontSize: 15, lineHeight: 1.8 }}>{message}</div>
      {requireText && (
        <div className="field" style={{ marginTop: 16 }}>
          <label>اكتب <b className="mono">{requireText}</b> للتأكيد</label>
          <input className="input" value={typed} onChange={(e) => setTyped(e.target.value)} dir="ltr" autoFocus />
        </div>
      )}
    </Modal>
  );
}

/* ---------- Toasts ---------- */
interface Toast { id: number; text: string; kind: 'ok' | 'err' | 'info' }
const ToastCtx = createContext<(text: string, kind?: Toast['kind']) => void>(() => {});
export function ToastProvider({ children }: { children: ReactNode }) {
  const [list, setList] = useState<Toast[]>([]);
  const push = useCallback((text: string, kind: Toast['kind'] = 'info') => {
    const id = Date.now() + Math.random();
    setList((l) => [...l, { id, text, kind }]);
    setTimeout(() => setList((l) => l.filter((t) => t.id !== id)), 3200);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div className="toast-host" aria-live="polite">{list.map((t) => <div key={t.id} className={`toast ${t.kind}`}>{t.text}</div>)}</div>
    </ToastCtx.Provider>
  );
}
export const useToast = () => useContext(ToastCtx);

/* ---------- Small bits ---------- */
export function RoleBadge({ role }: { role: Role }) {
  const cls = role === 'owner' ? 'badge-primary' : role === 'staff' ? 'badge-success' : 'badge-warn';
  return <span className={`badge ${cls}`}>{ROLE_LABELS[role]}</span>;
}
export function Avatar({ name, className = '' }: { name: string; className?: string }) {
  const initials = name.replace(/[^\p{L}\p{N} #]/gu, '').trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join('');
  return <div className={`avatar ${className}`}>{initials || '?'}</div>;
}
export function Spinner() { return <div className="spinner" role="status" aria-label="جارٍ التحميل" />; }

const rtf = new Intl.RelativeTimeFormat('ar', { numeric: 'auto' });
export function relTime(isoDate: string) {
  const diff = (new Date(isoDate).getTime() - Date.now()) / 1000;
  const abs = Math.abs(diff);
  if (abs < 60) return 'الآن';
  if (abs < 3600) return rtf.format(Math.round(diff / 60), 'minute');
  if (abs < 86400) return rtf.format(Math.round(diff / 3600), 'hour');
  if (abs < 86400 * 30) return rtf.format(Math.round(diff / 86400), 'day');
  return rtf.format(Math.round(diff / (86400 * 30)), 'month');
}
export const fmtDate = (iso: string) => new Intl.DateTimeFormat('ar-SA-u-ca-gregory-nu-latn', { dateStyle: 'medium' }).format(new Date(iso));
export const fmtDateTime = (iso: string) => new Intl.DateTimeFormat('ar-SA-u-ca-gregory-nu-latn', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(iso));
export const fmtNum = (n: number) => new Intl.NumberFormat('en-US').format(n);
