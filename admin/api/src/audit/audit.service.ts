import { Inject, Injectable, Logger } from '@nestjs/common';
import { Actor } from '../auth/auth-admin';
import { DATA_STORE, DataStore } from '../data/data-store';

/**
 * Records who changed what, in `admin_audit`. Firestore rules close that
 * collection to every client, so only this API can write or read it.
 */
@Injectable()
export class AuditService {
  private readonly log = new Logger('Audit');

  constructor(@Inject(DATA_STORE) private readonly store: DataStore) {}

  async record(actor: Actor, action: string, resource: string, id: string): Promise<void> {
    try {
      await this.store.create('admin_audit', this.store.newId('admin_audit'), {
        actor_uid: actor.uid,
        actor_email: actor.email,
        action,
        resource,
        target_id: id,
        at: new Date().toISOString(),
      });
    } catch (e) {
      // A failed log must not undo or block the change it describes.
      this.log.error(`Could not record ${action} ${resource}/${id}: ${e}`);
    }
  }

  async recent(limit = 20) {
    const docs = await this.store.list('admin_audit', { limit: 200 });
    return docs
      .map((d) => d.data)
      .sort((a, b) => String(b.at).localeCompare(String(a.at)))
      .slice(0, limit);
  }
}
