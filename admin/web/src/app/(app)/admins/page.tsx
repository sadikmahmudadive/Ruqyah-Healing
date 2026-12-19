'use client';

import { Plus, ShieldOff, Wand2 } from 'lucide-react';
import { FormEvent, useState } from 'react';
import { useAuth } from '@/components/AuthProvider';
import { ConfirmDialog, ErrorBanner, Spinner, useApiData, useToast } from '@/components/ui';
import { api } from '@/lib/api';

interface AdminRow {
  uid: string;
  email: string;
  name: string;
  super_admin: boolean;
  disabled: boolean;
}

const MIN_PASSWORD = 8;

/** 12 characters, no look-alikes, from the browser's own random source. */
function makePassword(): string {
  const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';
  const bytes = crypto.getRandomValues(new Uint32Array(12));
  return Array.from(bytes, (b) => chars[b % chars.length]).join('');
}

export default function AdminsPage() {
  const { state } = useAuth();
  const toast = useToast();
  const superAdmin = state.status === 'ready' && state.superAdmin;
  const myUid = state.status === 'ready' ? state.user.uid : '';

  const list = useApiData(
    () => (superAdmin ? api<{ items: AdminRow[] }>('/admins') : Promise.resolve(null)),
    [superAdmin],
    { refreshMs: 15_000 },
  );

  const [adding, setAdding] = useState(false);
  const [email, setEmail] = useState('');
  const [name, setName] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [removing, setRemoving] = useState<AdminRow | null>(null);

  if (!superAdmin) {
    return (
      <div className="banner error" role="alert">
        Only a super admin can manage admins.
      </div>
    );
  }

  function closeForm() {
    setAdding(false);
    setEmail('');
    setName('');
    setPassword('');
    setError('');
  }

  async function add(e: FormEvent) {
    e.preventDefault();
    setError('');
    if (password && password.length < MIN_PASSWORD) {
      setError(`A password needs at least ${MIN_PASSWORD} characters.`);
      return;
    }
    setBusy(true);
    try {
      const res = await api<{ uid: string; created: boolean }>('/admins', {
        method: 'POST',
        body: { email, name, password: password || undefined },
      });
      toast(res.created ? 'Admin account created.' : 'Existing account is now an admin.');
      closeForm();
      list.reload();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not add the admin.');
    } finally {
      setBusy(false);
    }
  }

  async function remove(a: AdminRow) {
    setBusy(true);
    try {
      await api(`/admins/${encodeURIComponent(a.uid)}`, { method: 'DELETE' });
      toast('Admin access removed.');
      list.reload();
    } catch (err) {
      toast(err instanceof Error ? err.message : 'Failed.', 'error');
    } finally {
      setBusy(false);
      setRemoving(null);
    }
  }

  const rows = list.data?.items ?? [];

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Admins</h1>
          <p>People who can sign in to this dashboard. Only super admins see this page.</p>
        </div>
        {!adding && (
          <button className="btn" onClick={() => setAdding(true)}>
            <Plus size={16} /> Add admin
          </button>
        )}
      </div>

      {adding && (
        <form className="card card-pad" onSubmit={add} style={{ marginBottom: 20 }}>
          <h2>Add an admin</h2>
          <p className="sub" style={{ marginTop: 0 }}>
            If the email already has an account in the app it becomes an admin. If not, an account is created for it,
            and you must set a password.
          </p>
          {error && (
            <div className="banner error" role="alert">
              {error}
            </div>
          )}
          <div className="field">
            <label htmlFor="admin-email">Email</label>
            <input id="admin-email" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </div>
          <div className="field">
            <label htmlFor="admin-name">Name (new accounts only)</label>
            <input id="admin-name" maxLength={80} value={name} onChange={(e) => setName(e.target.value)} />
          </div>
          <div className="field">
            <label htmlFor="admin-password">Password (new accounts only)</label>
            <div style={{ display: 'flex', gap: 8 }}>
              <input
                id="admin-password"
                autoComplete="new-password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
              <button type="button" className="btn ghost" onClick={() => setPassword(makePassword())}>
                <Wand2 size={16} /> Generate
              </button>
            </div>
            <span className="help">
              At least {MIN_PASSWORD} characters. Share it with them privately; it is not shown again.
            </span>
          </div>
          <div className="actions">
            <button type="button" className="btn ghost" onClick={closeForm} disabled={busy}>
              Cancel
            </button>
            <button className="btn" disabled={busy}>
              {busy ? 'Adding…' : 'Add admin'}
            </button>
          </div>
        </form>
      )}

      <div className="card">
        {list.loading && !list.data && <Spinner />}
        {list.error && (
          <div style={{ padding: 16 }}>
            <ErrorBanner message={list.error} onRetry={list.reload} />
          </div>
        )}
        {list.data && rows.length === 0 && <div className="empty">No admins.</div>}
        {rows.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Name</th>
                  <th>Email</th>
                  <th>Access</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {rows.map((a) => (
                  <tr key={a.uid}>
                    <td className="title-cell">{a.name || '–'}</td>
                    <td>{a.email}</td>
                    <td>
                      <span className="badge gold">{a.super_admin ? 'Super admin' : 'Admin'}</span>{' '}
                      {a.disabled && <span className="badge red">Blocked</span>}
                      {a.uid === myUid && <span className="sub"> You</span>}
                    </td>
                    <td style={{ textAlign: 'right' }}>
                      {!a.super_admin && (
                        <button className="btn ghost small" onClick={() => setRemoving(a)}>
                          <ShieldOff size={15} /> Remove admin
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
      <p className="sub" style={{ marginTop: 12 }}>
        Super admins can only be added or removed with the <code>set-admin</code> script on the server.
      </p>

      {removing && (
        <ConfirmDialog
          title="Remove admin access?"
          message={`${removing.name || removing.email} will lose access to the dashboard straight away. Their account stays.`}
          confirmLabel="Remove admin"
          danger
          busy={busy}
          onConfirm={() => remove(removing)}
          onCancel={() => setRemoving(null)}
        />
      )}
    </>
  );
}
