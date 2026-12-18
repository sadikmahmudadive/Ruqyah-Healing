import { FieldMeta } from './types';

/** What a new document's form starts with. */
export function defaults(fields: FieldMeta[]): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const f of fields) {
    if (f.readOnly) continue;
    if (f.defaultValue !== undefined) out[f.key] = f.defaultValue;
    else if (f.type === 'boolean') out[f.key] = false;
    else if (f.type === 'array' || f.type === 'strings') out[f.key] = [];
    else if (f.type === 'record') out[f.key] = {};
    else if (f.type === 'object') out[f.key] = defaults(f.fields ?? []);
    else if (f.type === 'select' && f.required) out[f.key] = f.options?.[0] ?? '';
  }
  return out;
}

/** A blank item for an array field (a new lesson, a new question). */
export function blankItem(field: FieldMeta): Record<string, unknown> {
  return defaults(field.fields ?? []);
}

/** ISO string -> value for <input type="datetime-local"> (local time). */
export function toLocalInput(iso: unknown): string {
  if (typeof iso !== 'string') return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** <input type="datetime-local"> value -> ISO string, or undefined when empty. */
export function fromLocalInput(value: string): string | undefined {
  if (!value) return undefined;
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? undefined : d.toISOString();
}

/** Text with one entry per line -> list, dropping blank lines. */
export function linesToList(text: string): string[] {
  return text.split('\n').map((s) => s.trim()).filter(Boolean);
}

export function listToLines(list: unknown): string {
  return Array.isArray(list) ? list.join('\n') : '';
}

/** Returns a copy of [obj] with the value at [path] replaced. */
export function setIn<T>(obj: T, path: (string | number)[], value: unknown): T {
  if (path.length === 0) return value as T;
  const [head, ...rest] = path;
  const copy: any = Array.isArray(obj) ? [...obj] : { ...(obj as object) };
  copy[head] = setIn(copy[head], rest, value);
  return copy;
}

/** A short human line for a value shown in a table cell. */
export function cellText(value: unknown): string {
  if (value === undefined || value === null || value === '') return '–';
  if (Array.isArray(value)) return value.length === 0 ? '–' : value.join(', ');
  if (typeof value === 'boolean') return value ? 'Yes' : 'No';
  if (typeof value === 'object') {
    const total = (value as { grand_total?: unknown }).grand_total;
    if (typeof total === 'number') return `৳ ${total}`;
    return '…';
  }
  return String(value);
}

export function formatDate(iso: unknown): string {
  if (typeof iso !== 'string') return '–';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '–';
  return d.toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' });
}

export function titleCase(s: string): string {
  return s.replace(/[_-]+/g, ' ').replace(/^\w/, (c) => c.toUpperCase());
}
