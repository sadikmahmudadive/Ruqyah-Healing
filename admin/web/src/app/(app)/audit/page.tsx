'use client';

import { ErrorBanner, Spinner, useApiData } from '@/components/ui';
import { api } from '@/lib/api';
import { formatDate, titleCase } from '@/lib/forms';

interface Entry {
  at: string;
  actor_email: string;
  action: string;
  resource: string;
  target_id: string;
}

export default function AuditPage() {
  const log = useApiData(() => api<{ items: Entry[] }>('/audit'), [], { refreshMs: 10_000 });
  return (
    <>
      <div className="page-head">
        <div>
          <h1>Activity log</h1>
          <p>The latest changes made through this dashboard.</p>
        </div>
      </div>
      <div className="card">
        {log.loading && <Spinner />}
        {log.error && (
          <div style={{ padding: 16 }}>
            <ErrorBanner message={log.error} onRetry={log.reload} />
          </div>
        )}
        {log.data && log.data.items.length === 0 && <div className="empty">No changes yet.</div>}
        {log.data && log.data.items.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>When</th>
                  <th>Who</th>
                  <th>What</th>
                  <th>Where</th>
                </tr>
              </thead>
              <tbody>
                {log.data.items.map((e, i) => (
                  <tr key={i}>
                    <td>{formatDate(e.at)}</td>
                    <td>{e.actor_email}</td>
                    <td>
                      <span className="badge">{titleCase(e.action)}</span>
                    </td>
                    <td className="sub">
                      {e.resource} / {e.target_id}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </>
  );
}
