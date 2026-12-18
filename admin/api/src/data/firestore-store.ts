import { Firestore, Timestamp } from 'firebase-admin/firestore';
import { AlreadyExistsError, DataStore, Doc, NotFoundError, WhereEq } from './data-store';

/** Production store over the Firebase Admin SDK (which ignores security rules). */
export class FirestoreStore implements DataStore {
  constructor(private readonly db: Firestore) {}

  async list(collection: string, opts: { limit?: number; where?: WhereEq } = {}): Promise<Doc[]> {
    let q: FirebaseFirestore.Query = this.db.collection(collection);
    if (opts.where) q = q.where(opts.where.field, '==', opts.where.value);
    if (opts.limit) q = q.limit(opts.limit);
    const snap = await q.get();
    return snap.docs.map((d) => ({ id: d.id, data: plain(d.data()) }));
  }

  async get(collection: string, id: string): Promise<Doc | null> {
    const d = await this.db.collection(collection).doc(id).get();
    return d.exists ? { id: d.id, data: plain(d.data() ?? {}) } : null;
  }

  async create(collection: string, id: string, data: Record<string, unknown>): Promise<void> {
    try {
      await this.db.collection(collection).doc(id).create(data);
    } catch (e: any) {
      // gRPC ALREADY_EXISTS
      if (e?.code === 6) throw new AlreadyExistsError(id);
      throw e;
    }
  }

  async update(collection: string, id: string, data: Record<string, unknown>): Promise<void> {
    try {
      // update() replaces each named field as a whole and fails on a missing
      // document, unlike set-with-merge which would quietly create one.
      await this.db.collection(collection).doc(id).update(data);
    } catch (e: any) {
      // gRPC NOT_FOUND
      if (e?.code === 5) throw new NotFoundError(id);
      throw e;
    }
  }

  async remove(collection: string, id: string): Promise<void> {
    await this.db.collection(collection).doc(id).delete();
  }

  async count(collection: string, where?: WhereEq): Promise<number> {
    let q: FirebaseFirestore.Query = this.db.collection(collection);
    if (where) q = q.where(where.field, '==', where.value);
    const snap = await q.count().get();
    return snap.data().count;
  }

  newId(collection: string): string {
    return this.db.collection(collection).doc().id;
  }
}

/** Firestore Timestamps become ISO strings so every field is plain JSON. */
function plain(data: FirebaseFirestore.DocumentData): Record<string, unknown> {
  return convert(data) as Record<string, unknown>;
}

function convert(v: unknown): unknown {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(convert);
  if (v && typeof v === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, x] of Object.entries(v)) out[k] = convert(x);
    return out;
  }
  return v;
}
