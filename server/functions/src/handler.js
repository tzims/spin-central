'use strict';
// Request handling, independent of Firebase so it can be tested with an in-memory store.
// `store` provides: transact(fn) where fn gets { get(path), set(path, data) }, deletePlayer(uid),
// read(path), topScores(collection, n) and countAbove(collection, best_x100).

const economy = require('./economy');
const { processSocial, SOCIAL_ACTIONS } = require('./social');

const MIN_SPIN_GAP_MS = 300; // stops scripted spamming; real spins take over a second
const LEADERBOARD_SIZE = 50;
const WEEK_SEC = 7 * economy.DAY_SEC;
const ACTIONS = new Set(['profile', 'spin', 'claim_daily', 'claim_mission', 'claim_topup', 'purchase', 'leaderboard', 'delete_account', ...SOCIAL_ACTIONS]);

async function processAction({ store, uid, action, args, nowMs, randInt, verifyPurchase, accountToken, sms = null, phoneSecret = 'test-only-secret' }) {
  if (!ACTIONS.has(action)) return { status: 404, body: { ok: false, error: 'unknown_action' } };
  if (action === 'delete_account') {
    await store.deletePlayer(uid);
    return { status: 200, body: { ok: true } };
  }
  const safeArgs = args && typeof args === 'object' && !Array.isArray(args) ? args : {};
  if (action === 'purchase') return processPurchase({ store, uid, jws: safeArgs.jws, nowMs, verifyPurchase, accountToken });
  if (action === 'leaderboard') return { status: 200, body: await processLeaderboard({ store, uid, nowMs }) };
  if (SOCIAL_ACTIONS.has(action)) return { status: 200, body: await processSocial({ store, uid, action, args: safeArgs, nowMs, randInt, sms, phoneSecret }) };
  const body = await store.transact(async (tx) => {
    const path = `players/${uid}`;
    const raw = await tx.get(path);
    if (action === 'spin' && raw && nowMs - (raw._t || 0) < MIN_SPIN_GAP_MS) {
      return { ok: false, error: 'too_fast' };
    }
    const now = Math.floor(nowMs / 1000);
    const p = economy.sanitizeProfile(raw, uid, now);
    const bestBefore = p.weekly.best_x100;
    const r = economy.handle(action, p, safeArgs, uid, now, randInt, false);
    tx.set(path, { ...p, _t: nowMs });
    // Weekly leaderboard entry, ranked by best win as a multiple of the bet (not by coins).
    if (r.ok && action === 'spin' && p.weekly.best_x100 > bestBefore) {
      tx.set(`leaderboards/${p.weekly.week}/scores/${uid}`, { name: p.name, best_x100: p.weekly.best_x100, level: p.level, at: now });
    }
    r.profile = p;
    r.uid = uid;
    return r;
  });
  return { status: 200, body };
}

// ---------------------------------------------------------------- weekly leaderboard

// Top players this week by best single win as a multiple of the bet, plus the caller's own rank.
// Read-only: nothing here changes coins. Players with equal scores share a rank.
async function processLeaderboard({ store, uid, nowMs }) {
  const now = Math.floor(nowMs / 1000);
  const week = economy.weekOf(now);
  const coll = `leaderboards/${week}/scores`;
  const p = economy.sanitizeProfile(await store.read(`players/${uid}`), uid, now);
  const mine = p.weekly.week === week ? p.weekly.best_x100 : 0;
  const top = await store.topScores(coll, LEADERBOARD_SIZE);
  let rank = 0;
  let prev = null;
  const rows = top.map((d, i) => {
    const best = Math.max(0, Math.trunc(Number(d.best_x100) || 0));
    if (best !== prev) rank = i + 1;
    prev = best;
    return { rank, name: String(d.name || 'Player').slice(0, 24), best_x100: best, level: Math.max(1, Math.trunc(Number(d.level) || 1)), me: d.id === uid };
  });
  const myRank = mine > 0 ? (await store.countAbove(coll, mine)) + 1 : 0;
  return {
    ok: true,
    week,
    ends_at: (week + 1) * WEEK_SEC - 3 * economy.DAY_SEC, // Monday 00:00 UTC
    top: rows,
    me: { rank: myRank, best_x100: mine, name: p.name },
  };
}

// ---------------------------------------------------------------- purchases

// Each App Store transaction can add coins once. The app sends it again if it never got our
// answer (e.g. lost signal), so a repeat from the same player is "ok" with nothing added.
async function processPurchase({ store, uid, jws, nowMs, verifyPurchase, accountToken }) {
  if (typeof jws !== 'string' || jws.length < 10 || jws.length > 20000) return { status: 400, body: { ok: false, error: 'bad_receipt' } };
  let t;
  try {
    t = await verifyPurchase(jws);
  } catch {
    return { status: 400, body: { ok: false, error: 'bad_receipt' } };
  }
  if (!economy.product(t.productId) || t.type !== 'Consumable') return { status: 400, body: { ok: false, error: 'unknown_product' } };
  if (t.revoked) return { status: 400, body: { ok: false, error: 'refunded' } };
  if (t.appAccountToken && accountToken && t.appAccountToken !== accountToken(uid)) return { status: 403, body: { ok: false, error: 'wrong_account' } };
  if (!/^[0-9A-Za-z_.:-]{1,64}$/.test(t.transactionId)) return { status: 400, body: { ok: false, error: 'bad_receipt' } };

  const body = await store.transact(async (tx) => {
    const now = Math.floor(nowMs / 1000);
    const recPath = `purchases/${t.transactionId}`;
    const rec = await tx.get(recPath);
    const p = economy.sanitizeProfile(await tx.get(`players/${uid}`), uid, now);
    let r;
    if (rec) {
      if (rec.uid !== uid) return { ok: false, error: 'already_used' };
      r = { ok: true, levels: [], achievements: [], missions_done: [], extra: 0, reward: 0, duplicate: true };
    } else {
      r = economy.grantPurchase(p, t.productId);
      tx.set(recPath, { uid, product_id: t.productId, coins: r.reward, environment: t.environment, at: now });
      tx.set(`players/${uid}`, { ...p, _t: nowMs });
    }
    r.transaction_id = t.transactionId;
    r.profile = p;
    r.uid = uid;
    return r;
  });
  return { status: body.ok ? 200 : 409, body };
}

// ---------------------------------------------------------------- rewarded ads

// Called for a verified AdMob callback. Each ad transaction pays once; the daily cap still applies.
async function processAdReward({ store, uid, transactionId, nowMs }) {
  return store.transact(async (tx) => {
    const recPath = `ad_rewards/${transactionId}`;
    if (await tx.get(recPath)) return { ok: true, duplicate: true };
    const now = Math.floor(nowMs / 1000);
    const raw = await tx.get(`players/${uid}`);
    if (!raw) return { ok: false, error: 'no_player' };
    const p = economy.sanitizeProfile(raw, uid, now);
    const r = economy.grantAdReward(p, now);
    tx.set(recPath, { uid, granted: r.ok, at: now });
    if (r.ok) tx.set(`players/${uid}`, { ...p, _t: raw._t || 0 });
    return r;
  });
}

// Simple in-memory store for tests and the local fake server.
function memoryStore() {
  const docs = new Map();
  return {
    docs,
    async transact(fn) {
      const writes = [];
      const out = await fn({
        get: async (path) => (docs.has(path) ? structuredClone(docs.get(path)) : null),
        set: (path, data) => writes.push([path, structuredClone(data)]),
      });
      for (const [path, data] of writes) docs.set(path, data);
      return out;
    },
    async deletePlayer(uid) {
      docs.delete(`players/${uid}`);
      docs.delete(`contacts/${uid}`);
      docs.delete(`phone_pending/${uid}`);
    },
    async read(path) {
      return docs.has(path) ? structuredClone(docs.get(path)) : null;
    },
    async topScores(coll, n) {
      return scoresIn(coll).sort((a, b) => b.best_x100 - a.best_x100 || a.at - b.at).slice(0, n);
    },
    async countAbove(coll, value) {
      return scoresIn(coll).filter((d) => d.best_x100 > value).length;
    },
  };
  function scoresIn(coll) {
    const out = [];
    for (const [path, data] of docs) {
      if (path.startsWith(coll + '/') && !path.slice(coll.length + 1).includes('/')) out.push({ id: path.slice(coll.length + 1), ...data });
    }
    return out;
  }
}

module.exports = { processAction, processAdReward, processLeaderboard, memoryStore, ACTIONS, LEADERBOARD_SIZE };
