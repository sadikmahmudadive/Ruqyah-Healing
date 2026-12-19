import { Auth, UserRecord } from 'firebase-admin/auth';
import { Actor, AuthAdmin, AuthUserInfo, NewAccount } from './auth-admin';

function info(u: UserRecord): AuthUserInfo {
  const admin = u.customClaims?.admin === true;
  return {
    uid: u.uid,
    email: u.email ?? '',
    name: u.displayName ?? '',
    disabled: u.disabled,
    admin,
    // A super admin is always an admin as well; the second claim alone means nothing.
    superAdmin: admin && u.customClaims?.superAdmin === true,
  };
}

export class FirebaseAuthAdmin implements AuthAdmin {
  constructor(private readonly auth: Auth) {}

  async verify(idToken: string): Promise<Actor> {
    // checkRevoked: a token revoked after a demotion stops working at once.
    const t = await this.auth.verifyIdToken(idToken, true);
    const admin = t.admin === true;
    return { uid: t.uid, email: t.email ?? '', admin, superAdmin: admin && t.superAdmin === true };
  }

  async setAdminClaim(uid: string, admin: boolean): Promise<void> {
    const user = await this.auth.getUser(uid);
    const claims = { ...(user.customClaims ?? {}) } as Record<string, unknown>;
    if (admin) claims.admin = true;
    else delete claims.admin;
    await this.auth.setCustomUserClaims(uid, claims);
    // The old token (still carrying the claim) must stop working.
    if (!admin) await this.auth.revokeRefreshTokens(uid);
  }

  async setDisabled(uid: string, disabled: boolean): Promise<void> {
    await this.auth.updateUser(uid, { disabled });
    if (disabled) await this.auth.revokeRefreshTokens(uid);
  }

  async getUsers(uids: string[]): Promise<AuthUserInfo[]> {
    const out: AuthUserInfo[] = [];
    // getUsers accepts 100 identifiers at a time.
    for (let i = 0; i < uids.length; i += 100) {
      const res = await this.auth.getUsers(uids.slice(i, i + 100).map((uid) => ({ uid })));
      for (const u of res.users) out.push(info(u));
    }
    return out;
  }

  async findByEmail(email: string): Promise<AuthUserInfo | null> {
    try {
      return info(await this.auth.getUserByEmail(email));
    } catch (e) {
      if ((e as { code?: string }).code === 'auth/user-not-found') return null;
      throw e;
    }
  }

  async createUser(account: NewAccount): Promise<string> {
    const u = await this.auth.createUser({
      email: account.email,
      password: account.password,
      displayName: account.displayName,
      emailVerified: false,
    });
    return u.uid;
  }

  async listAdmins(): Promise<AuthUserInfo[]> {
    const out: AuthUserInfo[] = [];
    let token: string | undefined;
    do {
      const page = await this.auth.listUsers(1000, token);
      for (const u of page.users) if (u.customClaims?.admin === true) out.push(info(u));
      token = page.pageToken;
    } while (token);
    return out;
  }

  async deleteUser(uid: string): Promise<void> {
    await this.auth.deleteUser(uid);
  }
}
