export type Doc = { id: string; data: Record<string, unknown> };

export interface WhereEq {
  field: string;
  value: unknown;
}

/**
 * Everything the API needs from the database. A seam: production uses
 * Firestore through the Admin SDK, tests use an in-memory copy.
 */
export interface DataStore {
  /** Up to [limit] documents, unordered; [where] is an equality filter. */
  list(collection: string, opts?: { limit?: number; where?: WhereEq }): Promise<Doc[]>;
  get(collection: string, id: string): Promise<Doc | null>;
  /** Creates the document; fails when it already exists. */
  create(collection: string, id: string, data: Record<string, unknown>): Promise<void>;
  /** Merges [data] into an existing document; fails when it is missing. */
  update(collection: string, id: string, data: Record<string, unknown>): Promise<void>;
  remove(collection: string, id: string): Promise<void>;
  count(collection: string, where?: WhereEq): Promise<number>;
  /** A fresh id for a new document. */
  newId(collection: string): string;
}

export const DATA_STORE = Symbol('DATA_STORE');

export class AlreadyExistsError extends Error {}
export class NotFoundError extends Error {}
