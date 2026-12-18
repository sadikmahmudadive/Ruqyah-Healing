import { Body, Controller, Delete, Get, Param, Post, Put, Query, Req } from '@nestjs/common';
import { Actor } from '../auth/auth-admin';
import { RESOURCES } from './definitions';
import { ResourcesService } from './resources.service';

@Controller()
export class ResourcesController {
  constructor(private readonly resources: ResourcesService) {}

  /** The resource descriptions the dashboard draws its tables and forms from. */
  @Get('meta')
  meta() {
    return { resources: RESOURCES };
  }

  @Get(':resource')
  list(@Param('resource') resource: string, @Query() query: Record<string, string>) {
    const { page, pageSize, q, ...filters } = query;
    return this.resources.list(resource, {
      page: clamp(Number(page) || 1, 1, 1000),
      pageSize: clamp(Number(pageSize) || 20, 1, 100),
      q,
      filters,
    });
  }

  @Get(':resource/:id')
  get(@Param('resource') resource: string, @Param('id') id: string) {
    return this.resources.get(resource, id);
  }

  @Post(':resource')
  create(@Param('resource') resource: string, @Body() body: unknown, @Req() req: { actor: Actor }) {
    return this.resources.create(resource, body, req.actor);
  }

  @Put(':resource/:id')
  update(
    @Param('resource') resource: string,
    @Param('id') id: string,
    @Body() body: unknown,
    @Req() req: { actor: Actor },
  ) {
    return this.resources.update(resource, id, body, req.actor);
  }

  @Delete(':resource/:id')
  async remove(@Param('resource') resource: string, @Param('id') id: string, @Req() req: { actor: Actor }) {
    await this.resources.remove(resource, id, req.actor);
    return { ok: true };
  }
}

function clamp(n: number, min: number, max: number) {
  return Math.min(max, Math.max(min, Math.floor(n)));
}
