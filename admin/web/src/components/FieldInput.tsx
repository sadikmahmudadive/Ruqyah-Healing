'use client';

import { ArrowDown, ArrowUp, Plus, Trash2 } from 'lucide-react';
import { blankItem, fromLocalInput, linesToList, listToLines, titleCase, toLocalInput } from '@/lib/forms';
import { FieldMeta } from '@/lib/types';

type Errors = Record<string, string>;

/** Draws one field of a resource, and nested groups and lists recursively. */
export function FieldInput(props: {
  field: FieldMeta;
  value: unknown;
  onChange: (v: unknown) => void;
  /** Dotted/indexed path of this field, matching the API's error keys. */
  path: string;
  errors: Errors;
  /** Editing an existing document: ids that name the document are locked. */
  locked?: boolean;
}) {
  const { field: f, value, onChange, path, errors } = props;
  const error = errors[path];
  const id = `f-${path}`;
  const disabled = f.readOnly || props.locked;

  const label = (
    <label htmlFor={id}>
      {f.label}
      {f.required && <span className="req"> *</span>}
    </label>
  );
  const foot = (
    <>
      {f.help && <span className="help">{f.help}</span>}
      {error && (
        <span className="err" role="alert">
          {error}
        </span>
      )}
    </>
  );

  switch (f.type) {
    case 'string':
    case 'url':
      return (
        <div className={`field ${error ? 'invalid' : ''}`}>
          {label}
          <input
            id={id}
            type={f.type === 'url' ? 'url' : 'text'}
            value={(value as string) ?? ''}
            disabled={disabled}
            maxLength={f.maxLength}
            onChange={(e) => onChange(e.target.value)}
            aria-invalid={!!error}
          />
          {foot}
        </div>
      );
    case 'text':
      return (
        <div className={`field span ${error ? 'invalid' : ''}`}>
          {label}
          <textarea
            id={id}
            value={(value as string) ?? ''}
            disabled={disabled}
            maxLength={f.maxLength}
            onChange={(e) => onChange(e.target.value)}
            aria-invalid={!!error}
          />
          {foot}
        </div>
      );
    case 'number':
      return (
        <div className={`field ${error ? 'invalid' : ''}`}>
          {label}
          <input
            id={id}
            type="number"
            inputMode="decimal"
            value={(value as number | undefined) ?? ''}
            disabled={disabled}
            min={f.min}
            max={f.max}
            step={f.integer ? 1 : 'any'}
            onChange={(e) => onChange(e.target.value === '' ? undefined : Number(e.target.value))}
            aria-invalid={!!error}
          />
          {foot}
        </div>
      );
    case 'boolean':
      return (
        <div className="field">
          <div className="check">
            <input id={id} type="checkbox" checked={value === true} disabled={disabled} onChange={(e) => onChange(e.target.checked)} />
            <label htmlFor={id}>{f.label}</label>
          </div>
          {foot}
        </div>
      );
    case 'select':
      return (
        <div className={`field ${error ? 'invalid' : ''}`}>
          {label}
          <select id={id} value={(value as string) ?? ''} disabled={disabled} onChange={(e) => onChange(e.target.value)} aria-invalid={!!error}>
            {!f.required && <option value="">–</option>}
            {(f.options ?? []).map((o) => (
              <option key={o} value={o}>
                {titleCase(o)}
              </option>
            ))}
          </select>
          {foot}
        </div>
      );
    case 'date':
      return (
        <div className={`field ${error ? 'invalid' : ''}`}>
          {label}
          <input
            id={id}
            type="datetime-local"
            value={toLocalInput(value)}
            disabled={disabled}
            onChange={(e) => onChange(fromLocalInput(e.target.value))}
            aria-invalid={!!error}
          />
          {foot}
        </div>
      );
    case 'strings':
      return (
        <div className={`field span ${error ? 'invalid' : ''}`}>
          {label}
          <StringsBox id={id} value={value} disabled={!!disabled} onChange={onChange} />
          {foot}
        </div>
      );
    case 'record':
      return (
        <div className={`field span ${error ? 'invalid' : ''}`}>
          <span className="label">{f.label}</span>
          <RecordEditor value={(value as Record<string, string[]>) ?? {}} disabled={!!disabled} onChange={onChange} />
          {foot}
        </div>
      );
    case 'object':
      return (
        <div className="field span">
          <div className="group">
            <div className="group-title">{f.label}</div>
            {disabled ? (
              <pre className="pre">{JSON.stringify(value ?? {}, null, 2)}</pre>
            ) : (
              <div className="form-grid">
                {(f.fields ?? []).map((c) => (
                  <FieldInput
                    key={c.key}
                    field={c}
                    value={(value as Record<string, unknown> | undefined)?.[c.key]}
                    onChange={(v) => onChange({ ...((value as object) ?? {}), [c.key]: v })}
                    path={`${path}.${c.key}`}
                    errors={errors}
                  />
                ))}
              </div>
            )}
            {foot}
          </div>
        </div>
      );
    case 'array':
      return <ArrayEditor {...props} />;
  }
}

function StringsBox(props: { id: string; value: unknown; disabled: boolean; onChange: (v: unknown) => void }) {
  // The text is kept as typed; blank lines are only dropped on save.
  return (
    <textarea
      id={props.id}
      value={listToLines(props.value)}
      disabled={props.disabled}
      rows={3}
      onChange={(e) => props.onChange(e.target.value.split('\n'))}
      onBlur={(e) => props.onChange(linesToList(e.target.value))}
    />
  );
}

function RecordEditor(props: { value: Record<string, string[]>; disabled: boolean; onChange: (v: unknown) => void }) {
  const rows = Object.entries(props.value);
  const set = (next: [string, string[]][]) => props.onChange(Object.fromEntries(next));
  return (
    <div className="items">
      {rows.map(([key, slots], i) => (
        <div className="record-row" key={i}>
          <input
            aria-label="Day"
            value={key}
            disabled={props.disabled}
            placeholder="Mon"
            onChange={(e) => set(rows.map((r, j) => (j === i ? [e.target.value, r[1]] : r)))}
          />
          <textarea
            aria-label={`Time slots for ${key || 'day'}`}
            rows={2}
            value={slots.join('\n')}
            disabled={props.disabled}
            placeholder={'10:00 AM\n11:00 AM'}
            onChange={(e) => set(rows.map((r, j) => (j === i ? [r[0], e.target.value.split('\n')] : r)))}
          />
          {!props.disabled && (
            <button type="button" className="btn danger icon" aria-label={`Remove ${key || 'day'}`} onClick={() => set(rows.filter((_, j) => j !== i))}>
              <Trash2 size={15} />
            </button>
          )}
        </div>
      ))}
      {!props.disabled && (
        <div>
          <button type="button" className="btn ghost small" onClick={() => set([...rows, ['', []]])}>
            <Plus size={15} /> Add day
          </button>
        </div>
      )}
    </div>
  );
}

function ArrayEditor(props: Parameters<typeof FieldInput>[0]) {
  const { field: f, value, onChange, path, errors } = props;
  const items = (Array.isArray(value) ? value : []) as Record<string, unknown>[];
  const disabled = f.readOnly || props.locked;
  const set = (next: Record<string, unknown>[]) => onChange(next);
  const move = (i: number, d: number) => {
    const j = i + d;
    if (j < 0 || j >= items.length) return;
    const copy = [...items];
    [copy[i], copy[j]] = [copy[j], copy[i]];
    set(copy);
  };
  const singular = f.label.replace(/s$/, '');

  if (disabled) {
    return (
      <div className="field span">
        <span className="label">{f.label}</span>
        <pre className="pre">{JSON.stringify(items, null, 2)}</pre>
      </div>
    );
  }

  return (
    <div className="field span">
      <div className="group">
        <div className="group-head">
          <div className="group-title">
            {f.label} ({items.length})
          </div>
          <button type="button" className="btn ghost small" onClick={() => set([...items, blankItem(f)])}>
            <Plus size={15} /> Add {singular.toLowerCase()}
          </button>
        </div>
        {errors[path] && <span className="err">{errors[path]}</span>}
        {items.length === 0 && <span className="help">Nothing here yet.</span>}
        <div className="items">
          {items.map((item, i) => (
            <div className="group" key={i} style={{ background: 'var(--card)' }}>
              <div className="group-head">
                <span className="group-title">
                  {singular} {i + 1}
                </span>
                <span className="actions">
                  <button type="button" className="btn ghost icon" aria-label="Move up" disabled={i === 0} onClick={() => move(i, -1)}>
                    <ArrowUp size={15} />
                  </button>
                  <button type="button" className="btn ghost icon" aria-label="Move down" disabled={i === items.length - 1} onClick={() => move(i, 1)}>
                    <ArrowDown size={15} />
                  </button>
                  <button type="button" className="btn danger icon" aria-label={`Remove ${singular.toLowerCase()} ${i + 1}`} onClick={() => set(items.filter((_, j) => j !== i))}>
                    <Trash2 size={15} />
                  </button>
                </span>
              </div>
              <div className="form-grid">
                {(f.fields ?? []).map((c) => (
                  <FieldInput
                    key={c.key}
                    field={c}
                    value={item[c.key]}
                    onChange={(v) => set(items.map((x, j) => (j === i ? { ...x, [c.key]: v } : x)))}
                    path={`${path}[${i}].${c.key}`}
                    errors={errors}
                  />
                ))}
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
