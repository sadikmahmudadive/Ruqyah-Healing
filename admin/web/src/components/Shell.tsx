'use client';

import {
  BookMarked,
  BookOpen,
  CalendarCheck,
  Image as ImageIcon,
  KeyRound,
  LayoutDashboard,
  LogOut,
  Menu,
  ShieldCheck,
  ScrollText,
  ShoppingBag,
  Stethoscope,
  Users,
  Video,
} from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';
import { useAuth } from './AuthProvider';
import { ThemeToggle } from './ThemeToggle';
import { ConfirmDialog } from './ui';

export const ICONS: Record<string, React.ReactNode> = {
  users: <Users size={18} />,
  courses: <BookOpen size={18} />,
  lessons: <Video size={18} />,
  therapists: <Stethoscope size={18} />,
  appointments: <CalendarCheck size={18} />,
  orders: <ShoppingBag size={18} />,
  wallpapers: <ImageIcon size={18} />,
  'doctor-codes': <KeyRound size={18} />,
  'ruqyah-topics': <BookMarked size={18} />,
};

const GROUPS: { label: string; items: { href: string; label: string; icon: React.ReactNode }[] }[] = [
  { label: 'Overview', items: [{ href: '/', label: 'Dashboard', icon: <LayoutDashboard size={18} /> }] },
  {
    label: 'People',
    items: [
      { href: '/users', label: 'Users', icon: ICONS.users },
      { href: '/therapists', label: 'Therapists', icon: ICONS.therapists },
      { href: '/doctor-codes', label: 'Practitioner codes', icon: ICONS['doctor-codes'] },
    ],
  },
  {
    label: 'Learning',
    items: [
      { href: '/courses', label: 'Courses', icon: ICONS.courses },
      { href: '/lessons', label: 'Learn lessons', icon: ICONS.lessons },
    ],
  },
  {
    label: 'Business',
    items: [
      { href: '/appointments', label: 'Appointments', icon: ICONS.appointments },
      { href: '/orders', label: 'Orders', icon: ICONS.orders },
    ],
  },
  {
    label: 'Content',
    items: [
      { href: '/ruqyah-topics', label: 'Ruqyah guide', icon: ICONS['ruqyah-topics'] },
      { href: '/wallpapers', label: 'Wallpapers', icon: ICONS.wallpapers },
    ],
  },
  { label: 'System', items: [{ href: '/audit', label: 'Activity log', icon: <ScrollText size={18} /> }] },
];

export function Shell({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  const { state, logout } = useAuth();
  const [open, setOpen] = useState(false);
  const [confirmOut, setConfirmOut] = useState(false);
  const [signingOut, setSigningOut] = useState(false);
  useEffect(() => setOpen(false), [path]);

  const email = state.status === 'ready' ? state.user.email : '';
  const superAdmin = state.status === 'ready' && state.superAdmin;
  const groups = GROUPS.map((g) =>
    g.label === 'People' && superAdmin
      ? { ...g, items: [...g.items, { href: '/admins', label: 'Admins', icon: <ShieldCheck size={18} /> }] }
      : g,
  );
  const active = (href: string) => (href === '/' ? path === '/' : path === href || path.startsWith(`${href}/`));

  return (
    <div className="shell">
      {open && <div className="scrim" onClick={() => setOpen(false)} />}
      <aside className={`sidebar ${open ? 'open' : ''}`} aria-label="Main navigation">
        <div className="brand">
          <div className="brand-mark">R</div>
          <div>
            <b>Ruqyah Healing</b>
            <span>Admin</span>
          </div>
        </div>
        <nav className="nav">
          {groups.map((g) => (
            <div key={g.label}>
              <div className="nav-label">{g.label}</div>
              {g.items.map((i) => (
                <Link key={i.href} href={i.href} aria-current={active(i.href) ? 'page' : undefined}>
                  {i.icon}
                  {i.label}
                </Link>
              ))}
            </div>
          ))}
        </nav>
        <div className="sidebar-foot">
          <div className="who">
            {email}
            {superAdmin && <span className="badge gold" style={{ marginLeft: 6 }}>Super admin</span>}
          </div>
          <div className="foot-actions">
            <button className="btn signout small" onClick={() => setConfirmOut(true)}>
              <LogOut size={15} /> Sign out
            </button>
            <ThemeToggle className="btn on-dark small icon" />
          </div>
        </div>
      </aside>
      {confirmOut && (
        <ConfirmDialog
          title="Sign out?"
          message="You will need to sign in again to use the dashboard."
          confirmLabel="Sign out"
          danger
          busy={signingOut}
          onCancel={() => setConfirmOut(false)}
          onConfirm={async () => {
            setSigningOut(true);
            try {
              await logout();
            } finally {
              setSigningOut(false);
              setConfirmOut(false);
            }
          }}
        />
      )}
      <div className="main">
        <div className="topbar">
          <button className="btn ghost icon" aria-label="Open menu" onClick={() => setOpen(true)}>
            <Menu size={18} />
          </button>
          <b>Ruqyah Healing Admin</b>
        </div>
        <main className="content">{children}</main>
      </div>
    </div>
  );
}
