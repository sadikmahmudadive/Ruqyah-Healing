import { ForbiddenException } from '@nestjs/common';

export interface Actor {
  uid: string;
  email: string;
  admin: boolean;
  /** Can manage other admins. Always also `admin`. */
  superAdmin: boolean;
}

export interface AuthUserInfo {
  uid: string;
  email: string;
  name: string;
  disabled: boolean;
  admin: boolean;
  superAdmin: boolean;
}

export interface NewAccount {
  email: string;
  password: string;
  displayName: string;
}

/** What the API needs from Firebase Auth; a seam so tests need no network. */
export interface AuthAdmin {
  /** Checks an ID token (signature, expiry, revocation). Throws when invalid. */
  verify(idToken: string): Promise<Actor>;
  /** Grants or removes `admin`. Never touches the super admin claim. */
  setAdminClaim(uid: string, admin: boolean): Promise<void>;
  setDisabled(uid: string, disabled: boolean): Promise<void>;
  getUsers(uids: string[]): Promise<AuthUserInfo[]>;
  /** The account with this email, or null. */
  findByEmail(email: string): Promise<AuthUserInfo | null>;
  /** Creates a sign-in account and returns its uid. */
  createUser(account: NewAccount): Promise<string>;
  /** Every account that carries the admin claim. */
  listAdmins(): Promise<AuthUserInfo[]>;
  deleteUser(uid: string): Promise<void>;
}

export const AUTH_ADMIN = Symbol('AUTH_ADMIN');

/** Admin management is reserved for super admins. */
export function requireSuperAdmin(actor: Actor): void {
  if (!actor.superAdmin) throw new ForbiddenException('Only a super admin can do this.');
}
