'use strict';
// Spin Central API (Firebase Cloud Functions v2, London region).
//
// One HTTPS function, "api". The game calls POST {url}/<action> with a Firebase ID token.
// Every coin change happens here inside a Firestore transaction; the phone only displays results.
// Actions: profile, spin, claim_daily, claim_mission, claim_topup, purchase, leaderboard, delete_account,
// join_board, claim_week, set_name, buy_cosmetic, equip_cosmetic,
// phone_start, phone_verify, set_marketing, referral_info, redeem_referral, claim_weekly, set_banner,
// claim_mastery, and the friends / gifts / clubs / chat / Spinoff actions in src/clubs.js.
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
const sms = require('./src/sms');

// Keyed hash for phone numbers (set PHONE_HASH_SECRET in functions/.env to a long random string).
const PHONE_SECRET = process.env.PHONE_HASH_SECRET || '';
const SMS = sms.fromEnv();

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
        del: (path) => t.delete(db.doc(path)),
      })
    ),
  deletePlayer: async (uid) => {
    // phones/{hash} is kept on purpose (no phone number in it): it stops the same number
    // claiming friend bonuses again with a new account. contacts/ holds the number and goes.
    const snap = await db.doc(`players/${uid}`).get();
    const p = snap.exists ? snap.data() : null;
    if (p && p.name_set > 0 && typeof p.name === 'string') await db.doc(`names/${p.name.toLowerCase()}`).delete();
    await db.doc(`players/${uid}`).delete();
    await db.doc(`contacts/${uid}`).delete();
    await db.doc(`phone_pending/${uid}`).delete();
    await auth.deleteUser(uid);
  },
  read: async (path) => {
    const snap = await db.doc(path).get();
    return snap.exists ? snap.data() : null;
  },
  // Uses Firestore's automatic single-field index on points: no index setup needed.
  topScores: async (coll, n) =>
    (await db.collection(coll).orderBy('points', 'desc').limit(n).get()).docs.map((d) => ({ id: d.id, ...d.data() })),
  countAbove: async (coll, value) => (await db.collection(coll).where('points', '>', value).count().get()).data().count,
  countAll: async (coll) => (await db.collection(coll).count().get()).data().count,
  // Single-field queries only, so Firestore's automatic indexes cover them (clubs by xp, wins or
  // name prefix; chat by time; a week's Spinoff members).
  query: async (coll, { where = [], orderBy = null, limit = 1000 } = {}) => {
    let q = db.collection(coll);
    for (const [field, op, value] of where) q = q.where(field, op, value);
    if (orderBy) q = q.orderBy(orderBy[0], orderBy[1]);
    return (await q.limit(limit).get()).docs.map((d) => ({ id: d.id, ...d.data() }));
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
      sms: PHONE_SECRET ? SMS : null,
      phoneSecret: PHONE_SECRET,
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
