import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { Actor } from '../auth/auth-admin';
import { AuditService } from '../audit/audit.service';
import { AlreadyExistsError, DATA_STORE, DataStore, Doc, NotFoundError } from '../data/data-store';
import { RESOURCE_BY_KEY } from './definitions';
import { ResourceMeta } from './meta';
import { ValidationError, validate } from './validate';

/** The most documents one list request reads. Admin-sized data fits easily. */
export const SCAN_LIMIT = 500;

export interface ListQuery {
  page: number;
  pageSize: number;
  q?: string;
  filters: Record<string, string>;
}

export interface ListResult {
  items: Record<string, unknown>[];
  total: number;
  page: number;
  pageSize: number;
  /** True when the collection holds more than one scan reads. */
  truncated: boolean;
}

@Injectable()
export class ResourcesService {
  constructor(
    @Inject(DATA_STORE) private readonly store: DataStore,
    private readonly audit: AuditService,
  ) {}

  meta(key: string): ResourceMeta {
    const meta = RESOURCE_BY_KEY.get(key);
    if (!meta) throw new NotFoundException(`Unknown resource "${key}".`);
    return meta;
  }

  async list(key: string, query: ListQuery): Promise<ListResult> {
    const meta = this.meta(key);
    // Equality filters on allowed keys only; the first goes to the database,
    // the rest and the text search are applied here. No composite indexes.
    const allowed = new Set((meta.filters ?? []).map((f) => f.key));
    const active = Object.entries(query.filters).filter(([k, v]) => allowed.has(k) && v !== '');
    const first = active[0];
    const docs = await this.store.list(meta.collection, {
      limit: SCAN_LIMIT,
      where: first ? { field: first[0], value: first[1] } : undefined,
    });

    let rows = docs.map((d) => this.shape(meta, d));
    for (const [k, v] of active.slice(1)) rows = rows.filter((r) => r[k] === v);

    const needle = query.q?.trim().toLowerCase();
    if (needle) {
      const fields = meta.searchFields ?? [meta.titleField];
      rows = rows.filter((r) => fields.some((f) => String(r[f] ?? '').toLowerCase().includes(needle)));
    }

    const sort = meta.sort;
    if (sort) {
      const dir = sort.direction === 'asc' ? 1 : -1;
      rows.sort((a, b) => dir * compare(a[sort.field], b[sort.field]));
    }

    const start = (query.page - 1) * query.pageSize;
    return {
      items: rows.slice(start, start + query.pageSize),
      total: rows.length,
      page: query.page,
      pageSize: query.pageSize,
      truncated: docs.length >= SCAN_LIMIT,
    };
  }

  async get(key: string, id: string): Promise<Record<string, unknown>> {
    const meta = this.meta(key);
    const doc = await this.store.get(meta.collection, id);
    if (!doc) throw new NotFoundException(`${meta.singular} not found.`);
    return this.shape(meta, doc);
  }

  async create(key: string, body: unknown, actor: Actor): Promise<Record<string, unknown>> {
    const meta = this.meta(key);
    if (!meta.canCreate) throw new BadRequestException(`${meta.label} cannot be created here.`);
    const data = this.check(meta, body, 'create');

    const id = meta.idFrom === 'auto' ? this.store.newId(meta.collection) : String(data[meta.idFrom] ?? '');
    if (!id || id.includes('/')) {
      throw new BadRequestException({ errors: { [meta.idFrom]: 'Use letters, numbers and dashes only.' } });
    }
    if (meta.createdAtField) data[meta.createdAtField] = new Date().toISOString();

    try {
      await this.store.create(meta.collection, id, data);
    } catch (e) {
      if (e instanceof AlreadyExistsError) {
        throw new ConflictException(`A ${meta.singular} with id "${id}" already exists.`);
      }
      throw e;
    }
    await this.audit.record(actor, 'create', meta.key, id);
    return this.get(key, id);
  }

  async update(key: string, id: string, body: unknown, actor: Actor): Promise<Record<string, unknown>> {
    const meta = this.meta(key);
    if (!meta.canUpdate) throw new BadRequestException(`${meta.label} cannot be edited here.`);
    const data = this.check(meta, body, 'update');
    // The id field is the document's name; editing it would orphan the old one.
    if (meta.idFrom !== 'auto') delete data[meta.idFrom];
    if (Object.keys(data).length === 0) throw new BadRequestException('Nothing to change.');
    try {
      await this.store.update(meta.collection, id, data);
    } catch (e) {
      if (e instanceof NotFoundError) throw new NotFoundException(`${meta.singular} not found.`);
      throw e;
    }
    await this.audit.record(actor, 'update', meta.key, id);
    return this.get(key, id);
  }

  async remove(key: string, id: string, actor: Actor): Promise<void> {
    const meta = this.meta(key);
    if (!meta.canDelete) throw new BadRequestException(`${meta.label} cannot be deleted here.`);
    const doc = await this.store.get(meta.collection, id);
    if (!doc) throw new NotFoundException(`${meta.singular} not found.`);
    await this.store.remove(meta.collection, id);
    // A revoked practitioner code must not stay on the profile, or the app
    // would keep showing the dead code instead of making a new one.
    if (meta.key === 'doctor-codes' && typeof doc.data.uid === 'string') {
      try {
        await this.store.update('users', doc.data.uid, { share_code: '' });
      } catch (e) {
        if (!(e instanceof NotFoundError)) throw e;
      }
    }
    await this.audit.record(actor, 'delete', meta.key, id);
  }

  /** Validation plus the rules that need the whole document. */
  private check(meta: ResourceMeta, body: unknown, mode: 'create' | 'update') {
    try {
      const data = validate(meta.fields, body, mode);
      if (meta.key === 'courses') this.checkCourse(data);
      return data;
    } catch (e) {
      if (e instanceof ValidationError) throw new BadRequestException({ message: 'Check the form.', errors: e.errors });
      throw e;
    }
  }

  /** Lesson ids must be unique across the whole course: progress is kept by id. */
  private checkCourse(data: Record<string, unknown>) {
    const modules = data.syllabus as { lessons?: { lesson_id?: string }[] }[] | undefined;
    if (!modules) return;
    const seen = new Set<string>();
    const errors: Record<string, string> = {};
    modules.forEach((m, mi) =>
      (m.lessons ?? []).forEach((l, li) => {
        const id = l.lesson_id ?? '';
        if (seen.has(id)) errors[`syllabus[${mi}].lessons[${li}].lesson_id`] = 'Used twice in this course.';
        seen.add(id);
      }),
    );
    if (Object.keys(errors).length > 0) throw new ValidationError(errors);
  }

  /** The document as the dashboard sees it: no hidden fields, plus its id. */
  private shape(meta: ResourceMeta, doc: Doc): Record<string, unknown> {
    const out: Record<string, unknown> = { ...doc.data };
    for (const h of meta.hidden ?? []) delete out[h];
    out.id = doc.id;
    return out;
  }
}

function compare(a: unknown, b: unknown): number {
  // Missing values sort last in either direction's reading of "smallest".
  if (a === undefined || a === null || a === '') return b === undefined || b === null || b === '' ? 0 : 1;
  if (b === undefined || b === null || b === '') return -1;
  if (typeof a === 'number' && typeof b === 'number') return a - b;
  return String(a).localeCompare(String(b));
}
