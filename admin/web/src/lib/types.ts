// Mirrors admin/api/src/resources/meta.ts, which the API sends at GET /meta.

export type FieldType =
  | 'string'
  | 'text'
  | 'url'
  | 'number'
  | 'boolean'
  | 'select'
  | 'date'
  | 'strings'
  | 'object'
  | 'array'
  | 'record';

export interface FieldMeta {
  key: string;
  label: string;
  type: FieldType;
  required?: boolean;
  readOnly?: boolean;
  options?: string[];
  min?: number;
  max?: number;
  integer?: boolean;
  maxLength?: number;
  help?: string;
  defaultValue?: unknown;
  /** strings: fewest entries, and a check each must pass (the API enforces both). */
  minItems?: number;
  itemRule?: 'ruqyah_ref';
  fields?: FieldMeta[];
}

export interface FilterMeta {
  key: string;
  label: string;
  options: string[];
}

export interface ResourceMeta {
  key: string;
  label: string;
  singular: string;
  collection: string;
  titleField: string;
  columns: string[];
  fields: FieldMeta[];
  filters?: FilterMeta[];
  searchFields?: string[];
  canCreate: boolean;
  canUpdate: boolean;
  canDelete: boolean;
  idFrom: string;
}

export type Row = Record<string, unknown> & { id: string };

export interface ListResult {
  items: Row[];
  total: number;
  page: number;
  pageSize: number;
  truncated: boolean;
}
