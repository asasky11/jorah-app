import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { getDataSource } from '../data';
import type { AdminMember, DataSource, SessionUser } from '../types';

interface AuthState {
  ds: DataSource | null;
  loading: boolean;
  session: SessionUser | null;
  member: AdminMember | null;
  /** مسجّل دخول لكن غير مصرح له */
  denied: boolean;
  signOut: () => Promise<void>;
  refresh: () => void;
}

const Ctx = createContext<AuthState | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [ds, setDs] = useState<DataSource | null>(null);
  const [session, setSession] = useState<SessionUser | null>(null);
  const [member, setMember] = useState<AdminMember | null>(null);
  const [loading, setLoading] = useState(true);
  const [denied, setDenied] = useState(false);
  const [tick, setTick] = useState(0);

  useEffect(() => { getDataSource().then(setDs); }, []);

  useEffect(() => {
    if (!ds) return;
    let cancelled = false;
    const unsub = ds.onAuthChange(async (u) => {
      setSession(u);
      if (!u) { setMember(null); setDenied(false); setLoading(false); return; }
      setLoading(true);
      try {
        const m = await ds.resolveMembership(u);
        if (cancelled) return;
        setMember(m); setDenied(!m);
      } catch { if (!cancelled) { setMember(null); setDenied(true); } }
      finally { if (!cancelled) setLoading(false); }
    });
    return () => { cancelled = true; unsub(); };
  }, [ds, tick]);

  const signOut = useCallback(async () => { await ds?.signOut(); }, [ds]);
  const refresh = useCallback(() => setTick((t) => t + 1), []);

  const value = useMemo<AuthState>(() => ({ ds, loading: loading || !ds, session, member, denied, signOut, refresh }), [ds, loading, session, member, denied, signOut, refresh]);
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useAuth() {
  const v = useContext(Ctx);
  if (!v) throw new Error('useAuth outside AuthProvider');
  return v;
}

/** يُستخدم داخل الشاشات المحمية فقط حيث العضوية مضمونة. */
export function useMember() {
  const { ds, member } = useAuth();
  if (!ds || !member) throw new Error('غير مصرح');
  return { ds, member };
}
