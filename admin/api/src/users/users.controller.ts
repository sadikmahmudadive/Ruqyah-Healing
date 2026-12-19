import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  Inject,
  NotFoundException,
  Param,
  Post,
  Query,
  Req,
} from '@nestjs/common';
import { AUTH_ADMIN, Actor, AuthAdmin, requireSuperAdmin } from '../auth/auth-admin';
import { AuditService } from '../audit/audit.service';
import { DATA_STORE, DataStore } from '../data/data-store';
import { ResourcesService } from '../resources/resources.service';

const PROTECTED = 'A super admin can only be changed with the set-admin script.';

/**
 * Account actions that touch Firebase Auth, not just the profile document.
 * Registered before the generic resource routes so these win.
 */
@Controller('users')
export class UsersController {
  constructor(
    @Inject(AUTH_ADMIN) private readonly auth: AuthAdmin,
    @Inject(DATA_STORE) private readonly store: DataStore,
    private readonly resources: ResourcesService,
    private readonly audit: AuditService,
  ) {}

  /** The usual list, with each account's admin and disabled flags added. */
  @Get()
  async list(@Query() query: Record<string, string>) {
    const { page, pageSize, q, ...filters } = query;
    const result = await this.resources.list('users', {
      page: Math.max(1, Number(page) || 1),
      pageSize: Math.min(100, Math.max(1, Number(pageSize) || 20)),
      q,
      filters,
    });
    const info = await this.auth.getUsers(result.items.map((u) => String(u.id)));
    const byUid = new Map(info.map((i) => [i.uid, i]));
    result.items = result.items.map((u) => ({
      ...u,
      is_admin: byUid.get(String(u.id))?.admin ?? false,
      is_super_admin: byUid.get(String(u.id))?.superAdmin ?? false,
      disabled: byUid.get(String(u.id))?.disabled ?? false,
    }));
    return result;
  }

  /** One profile, with the account's admin and disabled flags added. */
  @Get(':id')
  async one(@Param('id') id: string) {
    const user = await this.resources.get('users', id);
    const [info] = await this.auth.getUsers([id]);
    return {
      ...user,
      is_admin: info?.admin ?? false,
      is_super_admin: info?.superAdmin ?? false,
      disabled: info?.disabled ?? false,
    };
  }

  /** Make an account an admin, or take that away. Super admins only. */
  @Post(':id/admin')
  async setAdmin(@Param('id') id: string, @Body() body: { admin?: unknown }, @Req() req: { actor: Actor }) {
    requireSuperAdmin(req.actor);
    if (typeof body?.admin !== 'boolean') throw new BadRequestException('Send { "admin": true | false }.');
    if (id === req.actor.uid && !body.admin) {
      // Locking yourself out would leave nobody able to undo it from here.
      throw new ForbiddenException('You cannot remove your own admin access.');
    }
    const target = await this.requireAccount(id);
    if (target.superAdmin) throw new ForbiddenException(PROTECTED);
    await this.auth.setAdminClaim(id, body.admin);
    await this.audit.record(req.actor, body.admin ? 'grant-admin' : 'revoke-admin', 'users', id);
    return { ok: true };
  }

  /** Block or allow sign-in. A blocked account is signed out everywhere. */
  @Post(':id/disabled')
  async setDisabled(@Param('id') id: string, @Body() body: { disabled?: unknown }, @Req() req: { actor: Actor }) {
    if (typeof body?.disabled !== 'boolean') throw new BadRequestException('Send { "disabled": true | false }.');
    if (id === req.actor.uid) throw new ForbiddenException('You cannot block your own account.');
    const target = await this.requireAccount(id);
    if (target.superAdmin) throw new ForbiddenException(PROTECTED);
    await this.auth.setDisabled(id, body.disabled);
    await this.audit.record(req.actor, body.disabled ? 'block-user' : 'unblock-user', 'users', id);
    return { ok: true };
  }

  /** Deletes the sign-in account and the profile document. Irreversible. */
  @Delete(':id')
  async remove(@Param('id') id: string, @Req() req: { actor: Actor }) {
    if (id === req.actor.uid) throw new ForbiddenException('You cannot delete your own account.');
    const target = await this.requireAccount(id);
    if (target.superAdmin) throw new ForbiddenException(PROTECTED);
    await this.auth.deleteUser(id);
    await this.store.remove('users', id);
    await this.audit.record(req.actor, 'delete-user', 'users', id);
    return { ok: true };
  }

  private async requireAccount(id: string) {
    const [info] = await this.auth.getUsers([id]);
    if (!info) throw new NotFoundException('No such account.');
    return info;
  }
}
