#!/usr/bin/env node
/**
 * Makes an account an admin (or removes that), by email.
 *
 *   npm run set-admin -- you@example.com                    make an admin
 *   npm run set-admin -- you@example.com --super            make a super admin
 *   npm run set-admin -- you@example.com --revoke           remove all admin access
 *
 * A super admin is also an admin, and can add and remove other admins from the
 * dashboard. Super admins themselves can only be changed with this script.
 *
 * Needs GOOGLE_APPLICATION_CREDENTIALS to point at the Firebase service
 * account key. The account must sign out and in again (or the mobile app must
 * refresh its token) before the change shows.
 */
require('dotenv/config');
const { readFileSync } = require('node:fs');
const { cert, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

async function main() {
  const email = process.argv[2];
  const revoke = process.argv.includes('--revoke');
  const sup = process.argv.includes('--super');
  if (!email || email.startsWith('--')) {
    console.error('Usage: npm run set-admin -- <email> [--super | --revoke]');
    process.exit(1);
  }
  const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!keyPath) {
    console.error('Set GOOGLE_APPLICATION_CREDENTIALS to the service account key file.');
    process.exit(1);
  }
  initializeApp({ credential: cert(JSON.parse(readFileSync(keyPath, 'utf8'))) });

  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  const claims = { ...(user.customClaims || {}) };
  if (revoke) {
    delete claims.admin;
    delete claims.superAdmin;
  } else {
    claims.admin = true;
    if (sup) claims.superAdmin = true;
  }
  await auth.setCustomUserClaims(user.uid, claims);
  if (revoke) await auth.revokeRefreshTokens(user.uid);
  console.log(`${revoke ? 'Removed admin from' : sup ? 'Made super admin:' : 'Made admin:'} ${email} (${user.uid})`);
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});
