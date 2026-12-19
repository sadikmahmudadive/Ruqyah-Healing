import { DynamicModule, Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { AuditService } from './audit/audit.service';
import { AdminsController } from './admins/admins.controller';
import { AdminGuard } from './auth/admin.guard';
import { AUTH_ADMIN, AuthAdmin } from './auth/auth-admin';
import { DATA_STORE, DataStore } from './data/data-store';
import { ResourcesController } from './resources/resources.controller';
import { ResourcesService } from './resources/resources.service';
import { StatsController } from './stats/stats.controller';
import { UsersController } from './users/users.controller';

@Module({})
export class AppModule {
  /**
   * The two seams are passed in so production wires Firebase and tests wire
   * in-memory fakes. Controller order matters: specific routes (users, stats)
   * come before the generic `:resource` routes.
   */
  static register(deps: { store: DataStore; auth: AuthAdmin }): DynamicModule {
    return {
      module: AppModule,
      controllers: [AdminsController, UsersController, StatsController, ResourcesController],
      providers: [
        { provide: DATA_STORE, useValue: deps.store },
        { provide: AUTH_ADMIN, useValue: deps.auth },
        { provide: APP_GUARD, useClass: AdminGuard },
        AuditService,
        ResourcesService,
      ],
    };
  }
}
