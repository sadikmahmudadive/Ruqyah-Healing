'use client';

import { Ban, ShieldCheck, ShieldOff, Trash2, UserCheck } from 'lucide-react';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { api } from '@/lib/api';
import { useAuth } from './AuthProvider';
import { Row } from '@/lib/types';
import { ConfirmDialog, useToast } from './ui';

type Action = 'grant' | 'revoke' | 'block' | 'unblock' | 'delete';

const COPY: Record<Action, { title: string; message: (n: string) => string; confirm: string; danger?: boolean }> = {
  grant: {
    title: 'Make this person an admin?',
    message: (n) => `${n} will be able to change and delete anything in this dashboard and in the app's content.`,
    confirm: 'Make admin',
  },
  revoke: {
    title: 'Remove admin access?',
    message: (n) => `${n} will lose access to the dashboard straight away.`,
    confirm: 'Remove admin',
    danger: true,
  },
  block: {
    title: 'Block this account?',
    message: (n) => `${n} will be signed out everywhere and cannot sign in until you unblock.`,
    confirm: 'Block',
    danger: true,
  },
  unblock: { title: 'Unblock this account?', message: (n) => `${n} will be able to sign in again.`, confirm: 'Unblock' },
  delete: {
    title: 'Delete this account?',
    message: (n) =>
      `${n}'s sign-in and profile will be removed for good. Their appointments, orders and journal entries are not deleted. This cannot be undone.`,
    confirm: 'Delete account',
    danger: true,
  },
};

/** Account-level actions that go beyond editing the profile document. */
export function UserAccountPanel({ row, onChanged }: { row: Row; onChanged: () => void }) {
  const router = useRouter();
  const toast = useToast();
  const [pending, setPending] = useState<Action | null>(null);
  const [busy, setBusy] = useState(false);
  const { state } = useAuth();
  const iAmSuper = state.status === 'ready' && state.superAdmin;
  const isAdmin = row.is_admin === true;
  const isSuper = row.is_super_admin === true;
  const disabled = row.disabled === true;
  const name = String(row.name || row.email || 'This account');

  async function run(action: Action) {
    setBusy(true);
    try {
      const id = encodeURIComponent(row.id);
      if (action === 'grant' || action === 'revoke') {
        await api(`/users/${id}/admin`, { method: 'POST', body: { admin: action === 'grant' } });
      } else if (action === 'block' || action === 'unblock') {
        await api(`/users/${id}/disabled`, { method: 'POST', body: { disabled: action === 'block' } });
      } else {
        await api(`/users/${id}`, { method: 'DELETE' });
        toast('Account deleted.');
        router.replace('/users');
        return;
      }
      toast('Done.');
      onChanged();
    } catch (e) {
      toast(e instanceof Error ? e.message : 'Failed.', 'error');
    } finally {
      setBusy(false);
      setPending(null);
    }
  }

  return (
    <div className="card card-pad" style={{ marginTop: 20 }}>
      <h2>Account</h2>
      <p className="sub" style={{ marginTop: 0 }}>
        {row.email ? String(row.email) : 'No email'} ·{' '}
        {isSuper ? <span className="badge gold">Super admin</span> : isAdmin && <span className="badge gold">Admin</span>}{' '}
        {disabled ? <span className="badge red">Blocked</span> : <span className="badge">Active</span>}
      </p>
      <p className="sub">
        Health details and payment data are never shown here. An admin change takes effect the next time that person
        signs in or reloads.
      </p>
      <div className="actions">
        {iAmSuper && !isSuper && (isAdmin ? (
          <button className="btn ghost" onClick={() => setPending('revoke')}>
            <ShieldOff size={16} /> Remove admin
          </button>
        ) : (
          <button className="btn ghost" onClick={() => setPending('grant')}>
            <ShieldCheck size={16} /> Make admin
          </button>
        ))}
        {isSuper ? (
          <span className="sub">A super admin can only be changed with the set-admin script.</span>
        ) : disabled ? (
          <button className="btn ghost" onClick={() => setPending('unblock')}>
            <UserCheck size={16} /> Unblock
          </button>
        ) : (
          <button className="btn danger" onClick={() => setPending('block')}>
            <Ban size={16} /> Block
          </button>
        )}
        {!isSuper && (
          <button className="btn danger" onClick={() => setPending('delete')}>
            <Trash2 size={16} /> Delete account
          </button>
        )}
      </div>

      {pending && (
        <ConfirmDialog
          title={COPY[pending].title}
          message={COPY[pending].message(name)}
          confirmLabel={COPY[pending].confirm}
          danger={COPY[pending].danger}
          busy={busy}
          onConfirm={() => run(pending)}
          onCancel={() => setPending(null)}
        />
      )}
    </div>
  );
}
