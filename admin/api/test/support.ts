import { Actor, AuthAdmin, AuthUserInfo } from '../src/auth/auth-admin';
import { AlreadyExistsError, DataStore, Doc, NotFoundError, WhereEq } from '../src/data/data-store';

/** In-memory stand-in for Firestore. Collection paths are plain strings. */
export class MemoryStore implements DataStore {
  data = new Map<string, Map<string, Record<string, unknown>>>();
  private n = 0;

  private col(name: string) {
    if (!this.data.has(name)) this.data.set(name, new Map());
    return this.data.get(name)!;
  }

  seed(collection: string, id: string, doc: Record<string, unknown>) {
    this.col(collection).set(id, structuredClone(doc));
  }

  async list(collection: string, opts: { limit?: number; where?: WhereEq } = {}): Promise<Doc[]> {
    let docs = [...this.col(collection)].map(([id, data]) => ({ id, data: structuredClone(data) }));
    if (opts.where) docs = docs.filter((d) => d.data[opts.where!.field] === opts.where!.value);
    return opts.limit ? docs.slice(0, opts.limit) : docs;
  }

  async get(collection: string, id: string) {
    const d = this.col(collection).get(id);
    return d ? { id, data: structuredClone(d) } : null;
  }

  async create(collection: string, id: string, data: Record<string, unknown>) {
    if (this.col(collection).has(id)) throw new AlreadyExistsError(id);
    this.col(collection).set(id, structuredClone(data));
  }

  async update(collection: string, id: string, data: Record<string, unknown>) {
    const existing = this.col(collection).get(id);
    if (!existing) throw new NotFoundError(id);
    this.col(collection).set(id, { ...existing, ...structuredClone(data) });
  }

  async remove(collection: string, id: string) {
    this.col(collection).delete(id);
  }

  async count(collection: string, where?: WhereEq) {
    return (await this.list(collection, { where })).length;
  }

  newId() {
    return `auto${++this.n}`;
  }
}

export const ADMIN: Actor = { uid: 'admin1', email: 'admin@example.com', admin: true };
export const PLAIN: Actor = { uid: 'user1', email: 'user@example.com', admin: false };

/** Tokens are just the name of the actor: "admin" or "plain". */
export class FakeAuth implements AuthAdmin {
  accounts = new Map<string, AuthUserInfo>();
  deleted: string[] = [];

  async verify(token: string): Promise<Actor> {
    if (token === 'admin') return ADMIN;
    if (token === 'plain') return PLAIN;
    throw new Error('bad token');
  }
  async setAdminClaim(uid: string, admin: boolean) {
    const a = this.accounts.get(uid)!;
    this.accounts.set(uid, { ...a, admin });
  }
  async setDisabled(uid: string, disabled: boolean) {
    const a = this.accounts.get(uid)!;
    this.accounts.set(uid, { ...a, disabled });
  }
  async getUsers(uids: string[]) {
    return uids.map((u) => this.accounts.get(u)).filter((x): x is AuthUserInfo => !!x);
  }
  async deleteUser(uid: string) {
    this.accounts.delete(uid);
    this.deleted.push(uid);
  }
}
