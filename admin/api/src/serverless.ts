import type { IncomingMessage, ServerResponse } from 'node:http';
import { createApp } from './create-app';

let ready: Promise<(req: IncomingMessage, res: ServerResponse) => void> | undefined;

/** Vercel calls this for every request; the app is built once per warm instance. */
export default async function handler(req: IncomingMessage, res: ServerResponse): Promise<void> {
  ready ??= createApp()
    .then(async (app) => {
      await app.init();
      return app.getHttpAdapter().getInstance();
    })
    .catch((e) => {
      // Let the next request try again instead of caching the failure.
      ready = undefined;
      throw e;
    });
  try {
    (await ready)(req, res);
  } catch (e) {
    console.error(e);
    res.statusCode = 500;
    res.setHeader('Content-Type', 'application/json');
    res.end(JSON.stringify({ message: 'The admin API could not start. Check its environment variables.' }));
  }
}
