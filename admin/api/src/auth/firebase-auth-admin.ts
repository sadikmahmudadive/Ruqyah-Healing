import { Auth } from 'firebase-admin/auth';
import { Actor, AuthAdmin, AuthUserInfo } from './auth-admin';

export class FirebaseAuthAdmin implements AuthAdmin {
  constructor(private readonly auth: Auth) {}

  async verify(idToken: string): Promise<Actor> {
    // checkRevoked: a token revoked after a demotion stops working at once.
    const t = await this.auth.verifyIdToken(idToken, true);
    return { uid: t.uid, email: t.email ?? '', admin: t.admin === true };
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
      for (const u of res.users) {
        out.push({
          uid: u.uid,
          email: u.email ?? '',
          disabled: u.disabled,
          admin: u.customClaims?.admin === true,
        });
      }
    }
    return out;
  }

  async deleteUser(uid: string): Promise<void> {
    await this.auth.deleteUser(uid);
  }
}
