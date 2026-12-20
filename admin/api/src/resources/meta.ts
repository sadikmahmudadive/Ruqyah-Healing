/**
 * The description of one editable collection. The API validates writes with
 * it, and sends it to the dashboard (GET /api/meta) so the web app draws its
 * tables and forms from the same source and can never drift from the rules.
 */

export type FieldType =
  | 'string' // one line
  | 'text' // many lines
  | 'url'
  | 'number'
  | 'boolean'
  | 'select'
  | 'date' // stored as an ISO 8601 string, as the mobile app does
  | 'strings' // list of strings
  | 'object' // nested group of fields
  | 'array' // list of nested groups
  | 'record'; // map of key -> list of strings (opening hours)

export interface FieldMeta {
  key: string;
  label: string;
  type: FieldType;
  required?: boolean;
  /** Shown but never written (ids, owners, timestamps). */
  readOnly?: boolean;
  options?: string[]; // select
  min?: number;
  max?: number;
  integer?: boolean;
  maxLength?: number;
  help?: string;
  /** What a new document starts with. */
  defaultValue?: unknown;
  /** strings: fewest entries allowed. */
  minItems?: number;
  /**
   * strings: a check every entry must pass. 'ruqyah_ref' is a Quran verse
   * (surah:ayah) or a dua the app has (see ruqyah-refs.ts).
   */
  itemRule?: 'ruqyah_ref';
  /** object and array: the fields of one nested item. */
  fields?: FieldMeta[];
}

export interface FilterMeta {
  key: string;
  label: string;
  options: string[];
}

export interface ResourceMeta {
  /** URL segment: /api/<key>. */
  key: string;
  label: string;
  singular: string;
  collection: string;
  /** Field shown as the row title. */
  titleField: string;
  /** Columns of the table, in order. */
  columns: string[];
  fields: FieldMeta[];
  /** Fields never sent to the dashboard (health data, tokens). */
  hidden?: string[];
  filters?: FilterMeta[];
  /** Fields the search box looks in. */
  searchFields?: string[];
  /** Sort field and direction for the list. */
  sort?: { field: string; direction: 'asc' | 'desc' };
  canCreate: boolean;
  canUpdate: boolean;
  canDelete: boolean;
  /**
   * How a new document gets its id: 'auto', or the name of a field whose
   * value becomes the id (courses use course_id).
   */
  idFrom: 'auto' | string;
  /** Written to the document when it is created, as an ISO string. */
  createdAtField?: string;
}
