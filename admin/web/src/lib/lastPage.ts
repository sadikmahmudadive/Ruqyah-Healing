const KEY = 'admin-last-page';

/**
 * Only plain in-app paths may be restored. Anything else (another site, the
 * login page, an empty "new" form) is ignored, so a tampered or stale value can
 * never send the browser somewhere unexpected.
 */
export function isRestorable(path: string | null | undefined): path is string {
  if (!path || path.length > 500 || !path.startsWith('/') || path.startsWith('//') || path.includes('\\')) return false;
  // The search and filters (?q=…) travel with the path; judge the path alone.
  const where = path.split('?')[0];
  if (where === '/login' || where.startsWith('/login/')) return false;
  if (/\/new\/?$/.test(where)) return false;
  return true;
}

export function saveLastPage(path: string): void {
  if (!isRestorable(path)) return;
  try {
    localStorage.setItem(KEY, path);
  } catch {
    // Storage can be blocked; remembering is a convenience only.
  }
}

export function loadLastPage(): string | null {
  try {
    const v = localStorage.getItem(KEY);
    return isRestorable(v) ? v : null;
  } catch {
    return null;
  }
}
