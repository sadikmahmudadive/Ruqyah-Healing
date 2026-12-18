import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Inject,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { AUTH_ADMIN, Actor, AuthAdmin } from './auth-admin';

/** Every route needs a valid Firebase ID token that carries `admin: true`. */
@Injectable()
export class AdminGuard implements CanActivate {
  constructor(@Inject(AUTH_ADMIN) private readonly auth: AuthAdmin) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const req = context.switchToHttp().getRequest();
    // Browsers send a preflight without credentials; CORS answers it first.
    if (req.method === 'OPTIONS') return true;

    const header: string = req.headers['authorization'] ?? '';
    const match = /^Bearer (.+)$/.exec(header);
    if (!match) throw new UnauthorizedException('Sign in required.');

    let actor: Actor;
    try {
      actor = await this.auth.verify(match[1]);
    } catch {
      throw new UnauthorizedException('Your session is not valid. Sign in again.');
    }
    if (!actor.admin) throw new ForbiddenException('This account is not an admin.');
    req.actor = actor;
    return true;
  }
}
