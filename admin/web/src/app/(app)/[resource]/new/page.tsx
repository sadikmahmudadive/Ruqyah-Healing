'use client';

import { useParams } from 'next/navigation';
import { ResourceEditor } from '@/components/ResourceEditor';
import { ErrorBanner, Spinner, useApiData } from '@/components/ui';
import { loadResource } from '@/lib/meta';

export default function NewRecord() {
  const { resource } = useParams<{ resource: string }>();
  const meta = useApiData(() => loadResource(resource), [resource]);
  if (meta.loading) return <Spinner />;
  if (meta.error) return <ErrorBanner message={meta.error} onRetry={meta.reload} />;
  if (!meta.data || !meta.data.canCreate) return <div className="empty">New records cannot be added here.</div>;
  return <ResourceEditor meta={meta.data} />;
}
