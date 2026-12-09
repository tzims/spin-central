'use strict';
// Checks App Store purchases. The phone sends the StoreKit 2 signed transaction (a JWS);
// Apple's own library checks it was signed by Apple, for our app, and decodes it.
// Settings come from functions/.env (see .env.example): APPLE_BUNDLE_ID, APPLE_APP_ID.

const crypto = require('node:crypto');
const { SignedDataVerifier, Environment } = require('@apple/app-store-server-library');

// Apple's root certificates, fetched from apple.com over HTTPS on first use and kept in memory.
const ROOT_URLS = [
  'https://www.apple.com/certificateauthority/AppleRootCA-G3.cer',
  'https://www.apple.com/appleca/AppleIncRootCertificate.cer',
];
let verifiers = null;

async function loadVerifiers() {
  if (verifiers) return verifiers;
  const bundleId = process.env.APPLE_BUNDLE_ID;
  const appId = Number(process.env.APPLE_APP_ID || 0) || undefined;
  if (!bundleId) throw new Error('APPLE_BUNDLE_ID is not set');
  const roots = await Promise.all(
    ROOT_URLS.map(async (u) => {
      const r = await fetch(u);
      if (!r.ok) throw new Error(`apple root ${r.status}`);
      return Buffer.from(await r.arrayBuffer());
    })
  );
  verifiers = {
    // Production needs the numeric App Store app id (App Store Connect > App Information > Apple ID).
    production: appId ? new SignedDataVerifier(roots, true, Environment.PRODUCTION, bundleId, appId) : null,
    sandbox: new SignedDataVerifier(roots, true, Environment.SANDBOX, bundleId),
  };
  return verifiers;
}

/** Returns the decoded transaction, or throws. Tries production first, then sandbox (TestFlight and App Review). */
async function verifyTransaction(jws) {
  const v = await loadVerifiers();
  if (v.production) {
    try {
      return normalise(await v.production.verifyAndDecodeTransaction(jws));
    } catch {
      // fall through to sandbox
    }
  }
  return normalise(await v.sandbox.verifyAndDecodeTransaction(jws));
}

function normalise(t) {
  return {
    transactionId: String(t.transactionId || ''),
    productId: String(t.productId || ''),
    type: String(t.type || ''),
    environment: String(t.environment || ''),
    revoked: Boolean(t.revocationDate),
    appAccountToken: t.appAccountToken ? String(t.appAccountToken).toLowerCase() : '',
  };
}

/**
 * The UUID the app attaches to each purchase (StoreKit "appAccountToken"), derived from the player id.
 * Must match SpinCentral/scripts/core/store.gd account_token().
 */
function accountToken(uid) {
  const h = crypto.createHash('sha256').update(`spin-central:${uid}`).digest('hex');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-4${h.slice(13, 16)}-a${h.slice(17, 20)}-${h.slice(20, 32)}`;
}

module.exports = { verifyTransaction, accountToken };
