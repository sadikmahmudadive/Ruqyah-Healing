'use client';

import { ArrowLeft, Save, Trash2 } from 'lucide-react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { FormEvent, useState } from 'react';
import { ApiError, api } from '@/lib/api';
import { defaults } from '@/lib/forms';
import { ResourceMeta, Row } from '@/lib/types';
import { FieldInput } from './FieldInput';
import { ConfirmDialog, useToast } from './ui';

type Props = {
  meta: ResourceMeta;
  /** The existing document when editing; undefined when creating. */
  row?: Row;
  /** Extra panels shown under the form (account actions, enrolments). */
  children?: React.ReactNode;
  onSaved?: (row: Row) => void;
};

export function ResourceEditor({ meta, row, children, onSaved }: Props) {
  const router = useRouter();
  const toast = useToast();
  const editing = !!row;
  const [value, setValue] = useState<Record<string, unknown>>(() => (row ? { ...row } : defaults(meta.fields)));
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [banner, setBanner] = useState('');
  const [busy, setBusy] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);

  // Creating hides read-only fields; they only mean something once stored.
  const fields = editing ? meta.fields : meta.fields.filter((f) => !f.readOnly);
  const editable = editing ? meta.canUpdate : meta.canCreate;
  const title = editing ? String(row[meta.titleField] ?? row.id) : `New ${meta.singular}`;

  async function save(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setBanner('');
    setErrors({});
    try {
      const saved = await api<Row>(editing ? `/${meta.key}/${encodeURIComponent(row.id)}` : `/${meta.key}`, {
        method: editing ? 'PUT' : 'POST',
        body: value,
      });
      toast(`${editing ? 'Saved' : 'Created'} ${meta.singular}.`);
      if (editing) {
        setValue({ ...saved });
        onSaved?.(saved);
      } else {
        router.replace(`/${meta.key}/${encodeURIComponent(saved.id)}`);
      }
    } catch (err) {
      if (err instanceof ApiError) {
        setErrors(err.fieldErrors);
        setBanner(
          Object.keys(err.fieldErrors).length > 0
            ? `${err.message} ${Object.keys(err.fieldErrors).length} problem(s) are marked below.`
            : err.message,
        );
        // Bring the first problem into view.
        setTimeout(() => document.querySelector('.field.invalid, .err')?.scrollIntoView({ block: 'center', behavior: 'smooth' }), 50);
      } else {
        setBanner('Something went wrong.');
      }
    } finally {
      setBusy(false);
    }
  }

  async function remove() {
    if (!row) return;
    setBusy(true);
    try {
      await api(`/${meta.key}/${encodeURIComponent(row.id)}`, { method: 'DELETE' });
      toast(`Deleted ${meta.singular}.`);
      router.replace(`/${meta.key}`);
    } catch (err) {
      setConfirmDelete(false);
      setBanner(err instanceof Error ? err.message : 'Could not delete.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <div className="page-head">
        <div>
          <Link href={`/${meta.key}`} className="sub" style={{ display: 'inline-flex', gap: 6, alignItems: 'center' }}>
            <ArrowLeft size={14} /> {meta.label}
          </Link>
          <h1 style={{ marginTop: 6 }}>{title}</h1>
          {editing && <p>Id: {row.id}</p>}
        </div>
      </div>

      {banner && (
        <div className="banner error" role="alert">
          {banner}
        </div>
      )}

      <form onSubmit={save} noValidate>
        <div className="card card-pad">
          <div className="form-grid">
            {fields.map((f) => (
              <FieldInput
                key={f.key}
                field={f}
                value={value[f.key]}
                onChange={(v) => setValue({ ...value, [f.key]: v })}
                path={f.key}
                errors={errors}
                locked={editing && meta.idFrom === f.key}
              />
            ))}
          </div>
        </div>

        <div className="form-actions">
          {editable && (
            <button className="btn" disabled={busy}>
              <Save size={16} /> {busy ? 'Saving…' : editing ? 'Save changes' : `Create ${meta.singular}`}
            </button>
          )}
          {editing && meta.canDelete && (
            <button type="button" className="btn danger" disabled={busy} onClick={() => setConfirmDelete(true)}>
              <Trash2 size={16} /> Delete
            </button>
          )}
        </div>
      </form>

      {children}

      {confirmDelete && (
        <ConfirmDialog
          title={`Delete this ${meta.singular}?`}
          message={`“${title}” will be removed for everyone. This cannot be undone.`}
          confirmLabel="Delete"
          danger
          busy={busy}
          onConfirm={remove}
          onCancel={() => setConfirmDelete(false)}
        />
      )}
    </>
  );
}
