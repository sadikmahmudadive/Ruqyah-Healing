'use client';

import Link from 'next/link';
import { ICONS } from '@/components/Shell';
import { ErrorBanner, Spinner, StatusBadge, useApiData } from '@/components/ui';
import { api } from '@/lib/api';
import { cellText, formatDate, titleCase } from '@/lib/forms';

interface Stats {
  totals: Record<string, number>;
  users: { byRole: Record<string, number> };
  appointments: { byStatus: Record<string, number> };
  orders: { byStatus: Record<string, number> };
  courses: { enrollments: number; paidEnrollments: number; courseSalesBdt: number; simulatedPayments: boolean };
}
interface Recent {
  appointments: Record<string, unknown>[];
  orders: Record<string, unknown>[];
}

const TILES: { key: string; label: string; href: string; icon: string }[] = [
  { key: 'users', label: 'Users', href: '/users', icon: 'users' },
  { key: 'therapists', label: 'Therapists', href: '/therapists', icon: 'therapists' },
  { key: 'appointments', label: 'Appointments', href: '/appointments', icon: 'appointments' },
  { key: 'orders', label: 'Orders', href: '/orders', icon: 'orders' },
  { key: 'courses', label: 'Courses', href: '/courses', icon: 'courses' },
  { key: 'lessons', label: 'Learn lessons', href: '/lessons', icon: 'lessons' },
  { key: 'wallpapers', label: 'Wallpapers', href: '/wallpapers', icon: 'wallpapers' },
  { key: 'practitionerCodes', label: 'Practitioner codes', href: '/doctor-codes', icon: 'doctor-codes' },
];

function Bars({ data }: { data: Record<string, number> }) {
  const max = Math.max(1, ...Object.values(data));
  return (
    <div className="bars">
      {Object.entries(data).map(([k, v]) => (
        <div className="bar-row" key={k}>
          <span>{titleCase(k)}</span>
          <div className="bar-track">
            <div className="bar-fill" style={{ width: `${(v / max) * 100}%` }} />
          </div>
          <span className="v">{v}</span>
        </div>
      ))}
    </div>
  );
}

export default function Dashboard() {
  const stats = useApiData(() => api<Stats>('/stats'), [], { refreshMs: 30_000 });
  const recent = useApiData(() => api<Recent>('/recent'), [], { refreshMs: 30_000 });

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Dashboard</h1>
          <p>What is happening across the app.</p>
        </div>
      </div>

      {stats.error && <ErrorBanner message={stats.error} onRetry={stats.reload} />}
      {stats.loading && !stats.data && <Spinner />}

      {stats.data && (
        <>
          <div className="grid stats">
            {TILES.map((t) => (
              <Link key={t.key} href={t.href} className="card stat">
                <div className="ico">{ICONS[t.icon]}</div>
                <div>
                  <div className="num">{stats.data!.totals[t.key] ?? 0}</div>
                  <div className="lbl">{t.label}</div>
                </div>
              </Link>
            ))}
          </div>

          <div className="grid two">
            <div className="card card-pad">
              <h2>Appointments by status</h2>
              <Bars data={stats.data.appointments.byStatus} />
            </div>
            <div className="card card-pad">
              <h2>Orders by status</h2>
              <Bars data={stats.data.orders.byStatus} />
            </div>
            <div className="card card-pad">
              <h2>Users by role</h2>
              <Bars data={stats.data.users.byRole} />
            </div>
            <div className="card card-pad">
              <h2>Course enrolments</h2>
              <div className="bars">
                <div className="bar-row">
                  <span>Enrolled</span>
                  <div className="bar-track">
                    <div className="bar-fill" style={{ width: '100%' }} />
                  </div>
                  <span className="v">{stats.data.courses.enrollments}</span>
                </div>
                <div className="bar-row">
                  <span>Paid</span>
                  <div className="bar-track">
                    <div
                      className="bar-fill"
                      style={{
                        width: `${stats.data.courses.enrollments ? (stats.data.courses.paidEnrollments / stats.data.courses.enrollments) * 100 : 0}%`,
                      }}
                    />
                  </div>
                  <span className="v">{stats.data.courses.paidEnrollments}</span>
                </div>
              </div>
              <p className="sub" style={{ marginBottom: 0 }}>
                Sales ৳ {stats.data.courses.courseSalesBdt.toLocaleString()}
                {stats.data.courses.simulatedPayments && ' · payments in the app are simulated, so no money has moved.'}
              </p>
            </div>
          </div>
        </>
      )}

      <div className="grid two">
        <div className="card">
          <div className="card-pad" style={{ paddingBottom: 0 }}>
            <h2>Latest appointments</h2>
          </div>
          {recent.data?.appointments.length === 0 && <div className="empty">No appointments yet.</div>}
          <div className="table-wrap">
            <table>
              <tbody>
                {recent.data?.appointments.map((a) => (
                  <tr key={String(a.id)} className="click">
                    <td>
                      <Link href={`/appointments/${a.id}`}>
                        <div className="title-cell">{cellText(a.therapist_name)}</div>
                        <div className="sub">{formatDate(a.scheduled_time)}</div>
                      </Link>
                    </td>
                    <td>
                      <StatusBadge value={String(a.status ?? 'pending')} />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
        <div className="card">
          <div className="card-pad" style={{ paddingBottom: 0 }}>
            <h2>Latest orders</h2>
          </div>
          {recent.data?.orders.length === 0 && <div className="empty">No orders yet.</div>}
          <div className="table-wrap">
            <table>
              <tbody>
                {recent.data?.orders.map((o) => (
                  <tr key={String(o.id)} className="click">
                    <td>
                      <Link href={`/orders/${o.id}`}>
                        <div className="title-cell">{cellText(o.financials)}</div>
                        <div className="sub">{formatDate(o.created_at)}</div>
                      </Link>
                    </td>
                    <td>
                      <StatusBadge value={String(o.order_status ?? 'pending_payment')} />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </>
  );
}
