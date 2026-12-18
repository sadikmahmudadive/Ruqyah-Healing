import { api } from './api';
import { ResourceMeta } from './types';

let cache: Promise<ResourceMeta[]> | null = null;

/** The resource descriptions, fetched once per page load. */
export function loadMeta(): Promise<ResourceMeta[]> {
  if (!cache) {
    cache = api<{ resources: ResourceMeta[] }>('/meta')
      .then((r) => r.resources)
      .catch((e) => {
        cache = null; // let a later call try again
        throw e;
      });
  }
  return cache;
}

export async function loadResource(key: string): Promise<ResourceMeta | null> {
  return (await loadMeta()).find((r) => r.key === key) ?? null;
}
