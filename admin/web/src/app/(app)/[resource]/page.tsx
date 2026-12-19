'use client';

import { Plus, Search } from 'lucide-react';
import Link from 'next/link';
import { useParams, usePathname, useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useState } from 'react';
import { ErrorBanner, Spinner, StatusBadge, useApiData } from '@/components/ui';
import { api, qs } from '@/lib/api';
import { cellText, formatDate } from '@/lib/forms';
import { saveLastPage } from '@/lib/lastPage';
import { loadResource } from '@/lib/meta';
import { FieldMeta, ListResult, ResourceMeta } from '@/lib/types';

const PAGE_SIZE = 20;
const REFRESH_MS = 15_000;

export default function ResourceList() {
  const { resource } = useParams<{ resource: string }>();
  // Keyed, so moving to another section starts with a clean search box.
  return <List key={resource} resource={resource} />;
}

/**
 * The search, filters and page live in the address (?q=…&role=…&page=2), so a
 * reload, the back button and "remember the last page" all bring them back.
 */
function List({ resource }: { resource: string }) {
  const router = useRouter();
  const pathname = usePathname();
  const sp = useSearchParams();
  const meta = useApiData(() => loadResource(resource), [resource]);

  const q = sp.get('q') ?? '';
  const page = Math.max(1, Math.floor(Number(sp.get('page'))) || 1);
  // Only the filters this section really has; anything else in the address is ignored.
  const filters: Record<string, string> = {};
  for (const f of meta.data?.filters ?? []) {
    const v = sp.get(f.key);
    if (v && f.options.includes(v)) filters[f.key] = v;
  }

  function update(patch: Record<string, string | undefined>) {
    const next = new URLSearchParams(sp.toString());
    for (const [k, v] of Object.entries(patch)) {
      if (v) next.set(k, v);
      else next.delete(k);
    }
    const s = next.toString();
    router.replace(s ? `${pathname}?${s}` : pathname, { scroll: false });
  }

  const [search, setSearch] = useState(q);
  // Typing waits a moment before it goes into the address (and to the API).
  useEffect(() => {
    if (search === q) return;
    const t = setTimeout(() => update({ q: search || undefined, page: undefined }), 300);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [search]);
  // Back/forward changes the address; keep the box in step.
  useEffect(() => setSearch(q), [q]);

  // Remember this exact view for the next visit.
  const query = sp.toString();
  useEffect(() => saveLastPage(query ? `${pathname}?${query}` : pathname), [pathname, query]);

  const list = useApiData(
    () =>
      meta.data
        ? api<ListResult>(`/${resource}${qs({ page, pageSize: PAGE_SIZE, q, ...filters })}`)
        : Promise.resolve(null),
    [resource, page, q, JSON.stringify(filters), meta.data?.key],
    { refreshMs: REFRESH_MS },
  );

  if (meta.loading) return <Spinner />;
  if (meta.error) return <ErrorBanner message={meta.error} onRetry={meta.reload} />;
  const m = meta.data;
  if (!m) return <div className="empty">There is no “{resource}” section.</div>;

  const rows = list.data?.items ?? [];
  const total = list.data?.total ?? 0;
  const pages = Math.max(1, Math.ceil(total / PAGE_SIZE));
  const field = (key: string) => m.fields.find((f) => f.key === key);

  return (
    <>
      <div className="page-head">
        <div>
          <h1>{m.label}</h1>
          <p>
            {list.data ? `${total} ${total === 1 ? m.singular : m.label.toLowerCase()}` : ' '}
            {!m.canCreate && ' · created by the app, managed here'}
          </p>
        </div>
        {m.canCreate && (
          <Link href={`/${m.key}/new`} className="btn">
            <Plus size={16} /> New {m.singular}
          </Link>
        )}
      </div>

      <div className="card">
        <div className="toolbar">
          <div style={{ position: 'relative', flex: '1 1 220px', maxWidth: 300 }}>
            <Search size={16} style={{ position: 'absolute', left: 11, top: 12, color: 'var(--muted)' }} />
            <input
              aria-label={`Search ${m.label}`}
              placeholder={`Search ${m.label.toLowerCase()}`}
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ paddingLeft: 34, maxWidth: 'none' }}
            />
          </div>
          {(m.filters ?? []).map((f) => (
            <select
              key={f.key}
              aria-label={f.label}
              value={filters[f.key] ?? ''}
              onChange={(e) => update({ [f.key]: e.target.value || undefined, page: undefined })}
            >
              <option value="">All {f.label.toLowerCase()}</option>
              {f.options.map((o) => (
                <option key={o} value={o}>
                  {o.replace(/[_-]+/g, ' ')}
                </option>
              ))}
            </select>
          ))}
        </div>

        {list.error && (
          <div style={{ padding: 16 }}>
            <ErrorBanner message={list.error} onRetry={list.reload} />
          </div>
        )}
        {list.loading && !list.data && <Spinner />}
        {list.data?.truncated && (
          <div className="banner note" style={{ margin: 16 }}>
            Only the first 500 records are searched and listed. Use the filters to narrow down.
          </div>
        )}

        {list.data && rows.length === 0 && <div className="empty">Nothing found.</div>}
        {rows.length > 0 && (
          <div className="table-wrap" style={{ opacity: list.loading ? 0.6 : 1 }}>
            <table>
              <thead>
                <tr>
                  {m.columns.map((c) => (
                    <th key={c}>{field(c)?.label ?? c}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {rows.map((row) => (
                  <tr key={row.id} className="click" onClick={() => router.push(`/${m.key}/${encodeURIComponent(row.id)}`)}>
                    {m.columns.map((c, i) => (
                      <td key={c} className={i === 0 ? 'title-cell' : ''}>
                        {i === 0 ? (
                          <Link href={`/${m.key}/${encodeURIComponent(row.id)}`}>{cellText(row[c])}</Link>
                        ) : (
                          <Cell field={field(c)} meta={m} value={row[c]} row={row} />
                        )}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {total > PAGE_SIZE && (
          <div className="pager">
            <span>
              Page {page} of {pages}
            </span>
            <span className="actions">
              <button className="btn ghost small" disabled={page <= 1} onClick={() => update({ page: page - 1 > 1 ? String(page - 1) : undefined })}>
                Previous
              </button>
              <button className="btn ghost small" disabled={page >= pages} onClick={() => update({ page: String(page + 1) })}>
                Next
              </button>
            </span>
          </div>
        )}
      </div>
    </>
  );
}

function Cell({ field, meta, value, row }: { field?: FieldMeta; meta: ResourceMeta; value: unknown; row: Record<string, unknown> }) {
  if (field?.type === 'date') return <>{formatDate(value)}</>;
  if (field?.type === 'select' && typeof value === 'string' && value) return <StatusBadge value={value} />;
  if (field?.type === 'boolean') return <span className={`badge ${value ? '' : 'grey'}`}>{value ? 'Yes' : 'No'}</span>;
  if (field?.type === 'number' && field.key.includes('price') && typeof value === 'number') return <>৳ {value.toLocaleString()}</>;
  if (meta.key === 'users' && field?.key === 'role' && row.is_admin === true) {
    return (
      <>
        <StatusBadge value={String(value)} />{' '}
        <span className="badge gold">{row.is_super_admin === true ? 'Super admin' : 'Admin'}</span>
      </>
    );
  }
  return <>{cellText(value)}</>;
}
