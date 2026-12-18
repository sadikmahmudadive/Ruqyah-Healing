export interface Actor {
  uid: string;
  email: string;
  admin: boolean;
}

export interface AuthUserInfo {
  uid: string;
  email: string;
  disabled: boolean;
  admin: boolean;
}

/** What the API needs from Firebase Auth; a seam so tests need no network. */
export interface AuthAdmin {
  /** Checks an ID token (signature, expiry, revocation). Throws when invalid. */
  verify(idToken: string): Promise<Actor>;
  setAdminClaim(uid: string, admin: boolean): Promise<void>;
  setDisabled(uid: string, disabled: boolean): Promise<void>;
  getUsers(uids: string[]): Promise<AuthUserInfo[]>;
  deleteUser(uid: string): Promise<void>;
}

export const AUTH_ADMIN = Symbol('AUTH_ADMIN');
