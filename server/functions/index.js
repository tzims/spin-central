'use strict';
// Spin Central API (Firebase Cloud Functions v2, London region).
//
// One HTTPS function, "api". The game calls POST {url}/<action> with a Firebase ID token.
// Every coin change happens here inside a Firestore transaction; the phone only displays results.
// Actions: profile, spin, claim_daily, claim_mission, claim_topup, delete_account.
// The logic lives in src/handler.js (tested without Firebase); this file connects it to Firebase.

const { onRequest } = require('firebase-functions/v2/https');
const { setGlobalOptions } = require('firebase-functions/v2');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const crypto = require('node:crypto');
const { processAction, processAdReward } = require('./src/handler');
const apple = require('./src/apple');
const admob = require('./src/admob_ssv');

initializeApp();
const db = getFirestore();
const auth = getAuth();

setGlobalOptions({ region: 'europe-west2', maxInstances: 10 });

const firestoreStore = {
  transact: (fn) =>
    db.runTransaction((t) =>
      fn({
        get: async (path) => {
          const snap = await t.get(db.doc(path));
          return snap.exists ? snap.data() : null;
        },
        set: (path, data) => t.set(db.doc(path), data),
      })
    ),
  deletePlayer: async (uid) => {
    await db.doc(`players/${uid}`).delete();
    await auth.deleteUser(uid);
  },
};

async function uidFrom(req) {
  const m = (req.get('authorization') || '').match(/^Bearer (.+)$/);
  if (!m) return null;
  try {
    return (await auth.verifyIdToken(m[1])).uid;
  } catch {
    return null;
  }
}

exports.api = onRequest({ memory: '256MiB', timeoutSeconds: 15, cors: false }, async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ ok: false, error: 'method' });
  const uid = await uidFrom(req);
  if (!uid) return res.status(401).json({ ok: false, error: 'auth' });
  const action = req.path.replace(/^\/+|\/+$/g, '');
  try {
    const out = await processAction({
      store: firestoreStore, uid, action, args: req.body, nowMs: Date.now(),
      randInt: (n) => crypto.randomInt(n),
      verifyPurchase: apple.verifyTransaction,
      accountToken: apple.accountToken,
    });
    return res.status(out.status).json(out.body);
  } catch (e) {
    logger.error('api failure', { action, uid, message: e && e.message });
    return res.status(500).json({ ok: false, error: 'server' });
  }
});

// Google calls this after a player finishes a rewarded ad (AdMob server-side verification).
// Set this URL as the ad unit's "server-side verification" callback in the AdMob console.
exports.admobReward = onRequest({ memory: '256MiB', timeoutSeconds: 15 }, async (req, res) => {
  const q = req.originalUrl.includes('?') ? req.originalUrl.slice(req.originalUrl.indexOf('?') + 1) : '';
  if (!q) return res.status(200).send('ok'); // AdMob's "verify URL" check sends no parameters
  try {
    const v = admob.verifySsv(q, await admob.fetchKeys(), Date.now());
    if (!v.ok) {
      logger.warn('admob ssv rejected', { error: v.error });
      return res.status(400).send(v.error);
    }
    const r = await processAdReward({ store: firestoreStore, uid: v.uid, transactionId: v.transactionId, nowMs: Date.now() });
    return res.status(200).send(r.ok ? 'ok' : r.error);
  } catch (e) {
    logger.error('admob ssv failure', { message: e && e.message });
    return res.status(500).send('error'); // Google retries later
  }
});
