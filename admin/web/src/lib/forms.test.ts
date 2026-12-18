import { describe, expect, it } from 'vitest';
import { blankItem, cellText, defaults, fromLocalInput, linesToList, setIn, toLocalInput } from './forms';
import { FieldMeta } from './types';

const fields: FieldMeta[] = [
  { key: 'title', label: 'Title', type: 'string', required: true },
  { key: 'kind', label: 'Kind', type: 'select', options: ['video', 'article'], required: true },
  { key: 'active', label: 'Active', type: 'boolean', defaultValue: true },
  { key: 'seen', label: 'Seen', type: 'boolean' },
  { key: 'tags', label: 'Tags', type: 'strings' },
  { key: 'id', label: 'Id', type: 'string', readOnly: true },
  {
    key: 'modules',
    label: 'Modules',
    type: 'array',
    fields: [{ key: 'name', label: 'Name', type: 'string' }, { key: 'lessons', label: 'Lessons', type: 'array', fields: [] }],
  },
  { key: 'location', label: 'Location', type: 'object', fields: [{ key: 'city', label: 'City', type: 'string' }] },
];

describe('form helpers', () => {
  it('starts a new document with sensible defaults', () => {
    expect(defaults(fields)).toEqual({
      kind: 'video',
      active: true,
      seen: false,
      tags: [],
      modules: [],
      location: {},
    });
  });

  it('makes a blank nested item', () => {
    expect(blankItem(fields[6])).toEqual({ lessons: [] });
  });

  it('converts local date inputs both ways', () => {
    const iso = '2026-03-01T10:30:00.000Z';
    const local = toLocalInput(iso);
    expect(local).toMatch(/^\d{4}-\d\d-\d\dT\d\d:\d\d$/);
    expect(fromLocalInput(local)).toBe(iso);
    expect(fromLocalInput('')).toBeUndefined();
    expect(toLocalInput(undefined)).toBe('');
  });

  it('splits lines and drops blanks', () => {
    expect(linesToList(' a \n\n b\n')).toEqual(['a', 'b']);
  });

  it('replaces a nested value without touching the original', () => {
    const before = { modules: [{ name: 'A' }, { name: 'B' }] };
    const after = setIn(before, ['modules', 1, 'name'], 'C');
    expect(after.modules[1].name).toBe('C');
    expect(before.modules[1].name).toBe('B');
    expect(after.modules[0]).toBe(before.modules[0]);
  });

  it('writes table cells', () => {
    expect(cellText(undefined)).toBe('–');
    expect(cellText(['a', 'b'])).toBe('a, b');
    expect(cellText(true)).toBe('Yes');
    expect(cellText({ grand_total: 500 })).toBe('৳ 500');
  });
});
