'use client';

import { useParams } from 'next/navigation';
import { CourseEnrollments } from '@/components/CourseEnrollments';
import { ResourceEditor } from '@/components/ResourceEditor';
import { ErrorBanner, Spinner, useApiData } from '@/components/ui';
import { UserAccountPanel } from '@/components/UserAccountPanel';
import { api } from '@/lib/api';
import { loadResource } from '@/lib/meta';
import { Row } from '@/lib/types';

export default function EditRecord() {
  const params = useParams<{ resource: string; id: string }>();
  const resource = params.resource;
  const id = decodeURIComponent(params.id);

  const meta = useApiData(() => loadResource(resource), [resource]);
  const row = useApiData(() => api<Row>(`/${resource}/${encodeURIComponent(id)}`), [resource, id]);

  if (meta.loading || row.loading) return <Spinner />;
  const error = meta.error ?? row.error;
  if (error) return <ErrorBanner message={error} onRetry={() => (meta.error ? meta.reload() : row.reload())} />;
  if (!meta.data || !row.data) return <div className="empty">Not found.</div>;

  return (
    <ResourceEditor meta={meta.data} row={row.data}>
      {resource === 'users' && <UserAccountPanel row={row.data} onChanged={row.reload} />}
      {resource === 'courses' && <CourseEnrollments courseId={row.data.id} />}
    </ResourceEditor>
  );
}
