import { ServiceAccount, cert, getApps, initializeApp } from 'firebase-admin/app';
import { readFileSync } from 'node:fs';

/**
 * The Firebase service account, from one of:
 *   FIREBASE_SERVICE_ACCOUNT          the key's JSON, or that JSON in base64
 *                                     (hosting: there is no file to point at)
 *   GOOGLE_APPLICATION_CREDENTIALS    path to the key file (your computer)
 */
export function loadServiceAccount(env: NodeJS.ProcessEnv = process.env): ServiceAccount {
  const inline = env.FIREBASE_SERVICE_ACCOUNT?.trim();
  if (inline) {
    const text = inline.startsWith('{') ? inline : Buffer.from(inline, 'base64').toString('utf8');
    try {
      return JSON.parse(text) as ServiceAccount;
    } catch {
      throw new Error('FIREBASE_SERVICE_ACCOUNT is not valid JSON (or base64 of it).');
    }
  }
  const keyPath = env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!keyPath) {
    throw new Error(
      'Set FIREBASE_SERVICE_ACCOUNT (hosting) or GOOGLE_APPLICATION_CREDENTIALS (a key file) - see .env.example.',
    );
  }
  return JSON.parse(readFileSync(keyPath, 'utf8')) as ServiceAccount;
}

export function initFirebase(): void {
  if (getApps().length === 0) initializeApp({ credential: cert(loadServiceAccount()) });
}
