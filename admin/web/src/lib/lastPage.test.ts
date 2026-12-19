import { describe, expect, it } from 'vitest';
import { isRestorable } from './lastPage';

describe('isRestorable', () => {
  it('accepts ordinary pages', () => {
    for (const p of ['/', '/users', '/courses/tajweed-1', '/audit', '/admins', '/users?q=ali&role=doctor&page=2']) expect(isRestorable(p)).toBe(true);
  });

  it('refuses the login page and empty new-record forms', () => {
    for (const p of ['/login', '/login/x', '/login?x=1', '/courses/new', '/courses/new/', '/courses/new?x=1']) expect(isRestorable(p)).toBe(false);
  });

  it('refuses anything that could leave the app', () => {
    for (const p of ['https://evil.example', '//evil.example', '/\\evil.example', 'users', '', null, undefined]) {
      expect(isRestorable(p as string)).toBe(false);
    }
  });
});
