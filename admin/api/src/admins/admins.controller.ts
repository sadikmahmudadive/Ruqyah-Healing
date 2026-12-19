import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  Inject,
  NotFoundException,
  Param,
  Post,
  Req,
} from '@nestjs/common';
import { AUTH_ADMIN, Actor, AuthAdmin, requireSuperAdmin } from '../auth/auth-admin';
import { AuditService } from '../audit/audit.service';
import { DATA_STORE, DataStore } from '../data/data-store';

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
export const MIN_PASSWORD = 8;

/**
 * Who can use this dashboard. Every route here is for super admins only.
 * Registered before the generic resource routes so these win.
 */
@Controller('admins')
export class AdminsController {
  constructor(
    @Inject(AUTH_ADMIN) private readonly auth: AuthAdmin,
    @Inject(DATA_STORE) private readonly store: DataStore,
    private readonly audit: AuditService,
  ) {}

  @Get()
  async list(@Req() req: { actor: Actor }) {
    requireSuperAdmin(req.actor);
    const admins = await this.auth.listAdmins();
    const items = admins
      .map((a) => ({
        uid: a.uid,
        email: a.email,
        name: a.name,
        super_admin: a.superAdmin,
        disabled: a.disabled,
      }))
      // Super admins first, then by email.
      .sort((a, b) => Number(b.super_admin) - Number(a.super_admin) || a.email.localeCompare(b.email));
    return { items };
  }

  /**
   * Adds an admin. An email that already has an account is promoted; a new
   * email gets a fresh account (a password is then required) so the person
   * can sign in here or in the app.
   */
  @Post()
  async add(
    @Body() body: { email?: unknown; password?: unknown; name?: unknown },
    @Req() req: { actor: Actor },
  ) {
    requireSuperAdmin(req.actor);
    const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
    if (!EMAIL.test(email)) throw new BadRequestException('Enter a valid email address.');

    const existing = await this.auth.findByEmail(email);
    if (existing) {
      if (existing.admin) throw new ConflictException('This account is already an admin.');
      if (existing.disabled) throw new BadRequestException('This account is blocked. Unblock it first.');
      await this.auth.setAdminClaim(existing.uid, true);
      await this.audit.record(req.actor, 'grant-admin', 'users', existing.uid);
      return { uid: existing.uid, created: false };
    }

    const password = typeof body?.password === 'string' ? body.password : '';
    if (password.length < MIN_PASSWORD) {
      throw new BadRequestException(
        `No account uses this email yet. Set a password of at least ${MIN_PASSWORD} characters to create one.`,
      );
    }
    const name =
      (typeof body?.name === 'string' ? body.name.trim().slice(0, 80) : '') || email.split('@')[0];

    let uid: string;
    try {
      uid = await this.auth.createUser({ email, password, displayName: name });
    } catch (e) {
      // Firebase explains itself well enough (weak password, bad email).
      if (String((e as { code?: string }).code ?? '').startsWith('auth/')) {
        throw new BadRequestException((e as Error).message);
      }
      throw e;
    }
    try {
      await this.auth.setAdminClaim(uid, true);
    } catch (e) {
      // Do not leave a half-made account behind.
      await this.auth.deleteUser(uid).catch(() => undefined);
      throw e;
    }
    // The app expects a profile document next to the sign-in account.
    if (!(await this.store.get('users', uid))) {
      await this.store.create('users', uid, {
        user_id: uid,
        email,
        name,
        phone: '',
        role: 'patient',
        created_at: new Date().toISOString(),
      });
    }
    await this.audit.record(req.actor, 'create-admin', 'users', uid);
    return { uid, created: true };
  }

  /** Takes admin access away. The account itself stays. */
  @Delete(':uid')
  async remove(@Param('uid') uid: string, @Req() req: { actor: Actor }) {
    requireSuperAdmin(req.actor);
    if (uid === req.actor.uid) throw new ForbiddenException('You cannot remove your own admin access.');
    const [target] = await this.auth.getUsers([uid]);
    if (!target) throw new NotFoundException('No such account.');
    if (!target.admin) throw new NotFoundException('This account is not an admin.');
    if (target.superAdmin) {
      throw new ForbiddenException('A super admin can only be changed with the set-admin script.');
    }
    await this.auth.setAdminClaim(uid, false);
    await this.audit.record(req.actor, 'revoke-admin', 'users', uid);
    return { ok: true };
  }
}
