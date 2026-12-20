import { FieldMeta } from './meta';
import { isRuqyahRef } from './ruqyah-refs';

export type Mode = 'create' | 'update';

export class ValidationError extends Error {
  constructor(public readonly errors: Record<string, string>) {
    super('Validation failed');
  }
}

/**
 * Checks [body] against [fields] and returns only what may be written: unknown
 * keys and read-only fields are dropped, numbers and dates are normalised.
 * An update may send any subset; a create must send every required field.
 */
export function validate(
  fields: FieldMeta[],
  body: unknown,
  mode: Mode,
): Record<string, unknown> {
  const errors: Record<string, string> = {};
  const out = clean(fields, body, mode, '', errors);
  if (Object.keys(errors).length > 0) throw new ValidationError(errors);
  return out;
}

function clean(
  fields: FieldMeta[],
  body: unknown,
  mode: Mode,
  path: string,
  errors: Record<string, string>,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  if (!isPlainObject(body)) {
    errors[path || '_'] = 'Expected an object.';
    return out;
  }
  for (const f of fields) {
    if (f.readOnly) continue;
    const at = path ? `${path}.${f.key}` : f.key;
    const raw = body[f.key];
    const missing = raw === undefined || raw === null || raw === '';
    if (missing) {
      if (f.required && (mode === 'create' || raw !== undefined)) {
        errors[at] = 'Required.';
      }
      // An update leaves an omitted field alone; an empty optional text field
      // is stored empty so it can be cleared.
      if (raw === '' && !f.required && isTextual(f)) out[f.key] = '';
      continue;
    }
    const value = coerce(f, raw, mode, at, errors);
    if (value !== undefined) out[f.key] = value;
  }
  return out;
}

function isTextual(f: FieldMeta): boolean {
  return f.type === 'string' || f.type === 'text' || f.type === 'url';
}

function coerce(
  f: FieldMeta,
  raw: unknown,
  mode: Mode,
  at: string,
  errors: Record<string, string>,
): unknown {
  switch (f.type) {
    case 'string':
    case 'text':
    case 'url': {
      if (typeof raw !== 'string') return fail(errors, at, 'Expected text.');
      const v = raw.trim();
      const max = f.maxLength ?? (f.type === 'text' ? 5000 : 500);
      if (v.length > max) return fail(errors, at, `At most ${max} characters.`);
      if (f.type === 'url' && !/^https?:\/\/\S+$/i.test(v)) {
        return fail(errors, at, 'Enter a full http(s) address.');
      }
      return v;
    }
    case 'number': {
      const n = typeof raw === 'string' ? Number(raw) : raw;
      if (typeof n !== 'number' || !Number.isFinite(n)) {
        return fail(errors, at, 'Expected a number.');
      }
      if (f.integer && !Number.isInteger(n)) return fail(errors, at, 'Expected a whole number.');
      if (f.min !== undefined && n < f.min) return fail(errors, at, `At least ${f.min}.`);
      if (f.max !== undefined && n > f.max) return fail(errors, at, `At most ${f.max}.`);
      return n;
    }
    case 'boolean':
      if (typeof raw !== 'boolean') return fail(errors, at, 'Expected true or false.');
      return raw;
    case 'select':
      if (typeof raw !== 'string' || !(f.options ?? []).includes(raw)) {
        return fail(errors, at, `Choose one of: ${(f.options ?? []).join(', ')}.`);
      }
      return raw;
    case 'date': {
      if (typeof raw !== 'string' || Number.isNaN(Date.parse(raw))) {
        return fail(errors, at, 'Expected a date and time.');
      }
      return new Date(raw).toISOString();
    }
    case 'strings': {
      if (!Array.isArray(raw)) return fail(errors, at, 'Expected a list.');
      const items = raw.map((x) => (typeof x === 'string' ? x.trim() : x));
      if (items.some((x) => typeof x !== 'string')) return fail(errors, at, 'Expected a list of text.');
      const kept = (items as string[]).filter((x) => x !== '');
      if (kept.length > 200 || kept.some((x) => x.length > 500)) {
        return fail(errors, at, 'Too many or too long entries.');
      }
      if (f.minItems !== undefined && kept.length < f.minItems) {
        return fail(errors, at, `Add at least ${f.minItems}.`);
      }
      if (f.itemRule === 'ruqyah_ref') {
        const bad = kept.filter((x) => !isRuqyahRef(x));
        if (bad.length > 0) {
          return fail(errors, at, `Not a Quran verse or a dua the app has: ${bad.join(', ')}.`);
        }
      }
      return kept;
    }
    case 'object':
      return clean(f.fields ?? [], raw, 'create', at, errors);
    case 'array': {
      if (!Array.isArray(raw)) return fail(errors, at, 'Expected a list.');
      if (raw.length > 500) return fail(errors, at, 'Too many entries.');
      const items = raw.map((item, i) => clean(f.fields ?? [], item, 'create', `${at}[${i}]`, errors));
      return validateArrayRules(f, items, at, errors);
    }
    case 'record': {
      if (!isPlainObject(raw)) return fail(errors, at, 'Expected a map.');
      const out: Record<string, string[]> = {};
      for (const [k, v] of Object.entries(raw)) {
        if (!Array.isArray(v) || v.some((x) => typeof x !== 'string')) {
          return fail(errors, `${at}.${k}`, 'Expected a list of text.');
        }
        out[k] = (v as string[]).map((x) => x.trim()).filter((x) => x !== '');
      }
      return out;
    }
  }
}

/** Rules that need a whole list: quiz answers, and the correct answer. */
function validateArrayRules(
  f: FieldMeta,
  items: Record<string, unknown>[],
  at: string,
  errors: Record<string, string>,
): Record<string, unknown>[] {
  const keys = (f.fields ?? []).map((x) => x.key);
  if (keys.includes('options') && keys.includes('correct_index')) {
    items.forEach((q, i) => {
      const options = (q.options as string[] | undefined) ?? [];
      if (options.length < 2) errors[`${at}[${i}].options`] = 'Add at least two options.';
      const correct = q.correct_index as number | undefined;
      if (correct !== undefined && (correct < 0 || correct >= options.length)) {
        errors[`${at}[${i}].correct_index`] = 'Must point at one of the options.';
      }
    });
  }
  // Ids inside one list must be unique, or progress tracking mixes lessons up.
  const idKey = keys.find((k) => k.endsWith('_id'));
  if (idKey) {
    const seen = new Set<unknown>();
    items.forEach((item, i) => {
      const id = item[idKey];
      if (id === undefined) return;
      if (seen.has(id)) errors[`${at}[${i}].${idKey}`] = 'Must be unique.';
      seen.add(id);
    });
  }
  return items;
}

function fail(errors: Record<string, string>, at: string, message: string): undefined {
  errors[at] = message;
  return undefined;
}

function isPlainObject(v: unknown): v is Record<string, unknown> {
  return typeof v === 'object' && v !== null && !Array.isArray(v);
}
