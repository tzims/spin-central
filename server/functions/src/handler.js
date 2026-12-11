'use strict';
// Request handling, independent of Firebase so it can be tested with an in-memory store.
// `store` provides: transact(fn) where fn gets { get(path), set(path, data), del(path) }, deletePlayer(uid),
// read(path), topScores(collection, n), countAbove(collection, points) and countAll(collection).
//
// Firestore layout for the weekly boards:
//   boards/{week}_{machine}/scores/{uid}  { name, points, level, at }
//   activity/{utc day}                    { players }  (different players seen that day; sets the rival count)
//   names/{lower-case name}               { uid }      (keeps usernames unique)

const economy = require('./economy');
const { processSocial, SOCIAL_ACTIONS } = require('./social');
const { processClubs, afterSpin, forgetPlayer, CLUB_ACTIONS } = require('./clubs');

const MIN_SPIN_GAP_MS = 300; // stops scripted spamming; real spins take over a second
const LEADERBOARD_SIZE = 50;
const ACTIONS = new Set(['profile', 'spin', 'claim_daily', 'claim_mission', 'claim_topup', 'claim_starter_mission', 'purchase', 'leaderboard', 'delete_account',
  'join_board', 'claim_week', 'set_name', 'buy_cosmetic', 'equip_cosmetic', 'claim_weekly', 'set_banner', 'claim_mastery',
  ...SOCIAL_ACTIONS, ...CLUB_ACTIONS]);
const boardPath = (week, mid) => `boards/${week}_${mid}/scores`;

async function processAction({ store, uid, action, args, nowMs, randInt, verifyPurchase, accountToken, sms = null, phoneSecret = 'test-only-secret' }) {
  if (!ACTIONS.has(action)) return { status: 404, body: { ok: false, error: 'unknown_action' } };
  if (action === 'delete_account') {
    await forgetPlayer(store, uid, nowMs, randInt);
    await store.deletePlayer(uid);
    return { status: 200, body: { ok: true } };
  }
  const safeArgs = args && typeof args === 'object' && !Array.isArray(args) ? args : {};
  if (action === 'purchase') return processPurchase({ store, uid, jws: safeArgs.jws, nowMs, verifyPurchase, accountToken });
  if (action === 'leaderboard') return { status: 200, body: await processLeaderboard({ store, uid, nowMs, machine: String(safeArgs.machine ?? 'volt_grid') }) };
  if (action === 'claim_week') return { status: 200, body: await processClaimWeek({ store, uid, nowMs }) };
  if (action === 'set_name') return { status: 200, body: await processSetName({ store, uid, nowMs, name: safeArgs.name }) };
  if (SOCIAL_ACTIONS.has(action)) return { status: 200, body: await processSocial({ store, uid, action, args: safeArgs, nowMs, randInt, sms, phoneSecret }) };
  if (CLUB_ACTIONS.has(action)) return { status: 200, body: await processClubs({ store, uid, action, args: safeArgs, nowMs, randInt }) };
  const body = await store.transact(async (tx) => {
    const path = `players/${uid}`;
    const raw = await tx.get(path);
    if (action === 'spin' && raw && nowMs - (raw._t || 0) < MIN_SPIN_GAP_MS) {
      return { ok: false, error: 'too_fast' };
    }
    const now = Math.floor(nowMs / 1000);
    const day = economy.dayOf(now);
    const firstToday = !raw || raw._d !== day;
    const activity = firstToday ? await tx.get(`activity/${day}`) : null; // Firestore: reads before writes
    const p = economy.sanitizeProfile(raw, uid, now);
    // On opening the app, refresh the player's copy of their club (its rank sets their XP bonus).
    if (action === 'profile' && p.club.id) {
      const club = await tx.get(`clubs/${p.club.id}`);
      if (club && club.members && club.members[uid]) {
        p.club.rank = economy.clubRank(club.xp || 0);
        p.club.best_rank = Math.max(p.club.best_rank, p.club.rank);
        p.club.name = String(club.name || '').slice(0, 24);
        p.club.tag = String(club.tag || '').slice(0, 5);
        p.club.boost_until = Math.max(0, Number(club.boost_until) || 0);
      } else {
        p.club = { ...economy.newClubInfo(), best_rank: p.club.best_rank, left_at: 0 };
      }
    }
    const r = economy.handle(action, p, safeArgs, uid, now, randInt, false);
    tx.set(path, { ...p, _t: action === 'spin' ? nowMs : (raw && raw._t) || 0, _d: day, _c: (raw && raw._c) || 0 });
    if (action === 'spin') afterSpin(tx, uid, p, r, nowMs);
    // Count each player once a day: this decides how many rivals next week's boards get.
    if (firstToday) tx.set(`activity/${day}`, { players: ((activity && activity.players) || 0) + 1 });
    // Board entry: written on joining and whenever the score goes up.
    const mid = String(safeArgs.machine ?? '');
    if (r.ok && (action === 'join_board' || (action === 'spin' && r.points > 0))) {
      tx.set(`${boardPath(p.weekly.week, mid)}/${uid}`, { name: p.name, points: p.weekly.boards[mid], level: p.level, at: now });
    }
    r.profile = p;
    r.uid = uid;
    return r;
  });
  return { status: 200, body };
}

// ---------------------------------------------------------------- weekly leaderboards

// Rivals on a week's boards: set by how many people played on the day before the week began,
// so the number stays fixed all week and drops to none once the game has 1,000 players a day.
async function rivalsFor(store, week, mid, now) {
  const dayBefore = economy.dayOf(economy.weekStartsAt(week)) - 1;
  const act = await store.read(`activity/${dayBefore}`);
  return economy.rivals(week, mid, economy.rivalCount(act ? act.players : 0)).map((r) => ({ ...r, points: economy.rivalPoints(r, week, now) }));
}

// Rank on a board (equal points share a rank) and how many are on it, rivals included.
async function placeOn(store, week, mid, points, now) {
  const coll = boardPath(week, mid);
  const rivals = await rivalsFor(store, week, mid, now);
  const above = (await store.countAbove(coll, points)) + rivals.filter((r) => r.points > points).length;
  const total = (await store.countAll(coll)) + rivals.length;
  return { rank: above + 1, total };
}

// One machine's board this week: the top 50 (players and rivals) plus the caller's own place.
async function processLeaderboard({ store, uid, nowMs, machine }) {
  if (!economy.PLAYABLE.includes(machine)) return { ok: false, error: 'unknown_machine' };
  const now = Math.floor(nowMs / 1000);
  const week = economy.weekOf(now);
  const coll = boardPath(week, machine);
  const p = economy.sanitizeProfile(await store.read(`players/${uid}`), uid, now);
  economy.refresh(p, uid, now);
  const joined = Object.prototype.hasOwnProperty.call(p.weekly.boards, machine);
  const mine = joined ? p.weekly.boards[machine] : 0;
  const real = (await store.topScores(coll, LEADERBOARD_SIZE)).map((d) => ({
    name: String(d.name || 'Player').slice(0, 24),
    points: Math.max(0, Math.trunc(Number(d.points) || 0)),
    level: Math.max(1, Math.trunc(Number(d.level) || 1)),
    me: d.id === uid,
    rival: false,
    at: Number(d.at) || 0,
  }));
  const rivals = (await rivalsFor(store, week, machine, now)).map((r) => ({ name: r.name, points: r.points, level: r.level, me: false, rival: true, at: 0 }));
  const all = [...real, ...rivals].sort((a, b) => b.points - a.points || a.at - b.at).slice(0, LEADERBOARD_SIZE);
  let rank = 0;
  let prev = null;
  const top = all.map((d, i) => {
    if (d.points !== prev) rank = i + 1;
    prev = d.points;
    return { rank, name: d.name, points: d.points, level: d.level, me: d.me, rival: d.rival };
  });
  const place = joined ? await placeOn(store, week, machine, mine, now) : { rank: 0, total: (await store.countAll(coll)) + rivals.length };
  return {
    ok: true,
    machine,
    week,
    ends_at: economy.weekStartsAt(week + 1),
    top,
    total: place.total,
    me: { rank: place.rank, points: mine, name: p.name, joined, tier: joined ? economy.rewardTier(place.rank, place.total) : -1 },
    boards: Object.keys(p.weekly.boards),
    max_boards: economy.MAX_BOARDS,
  };
}

// Pays last week's rewards once. Final ranks come from the finished week's boards, which no longer change.
async function processClaimWeek({ store, uid, nowMs }) {
  const now = Math.floor(nowMs / 1000);
  const before = economy.sanitizeProfile(await store.read(`players/${uid}`), uid, now);
  economy.refresh(before, uid, now);
  const lw = before.last_week;
  const places = {};
  if (!lw.claimed) {
    for (const [mid, pts] of Object.entries(lw.boards)) places[mid] = await placeOn(store, lw.week, mid, pts, economy.weekStartsAt(lw.week + 1));
  }
  return store.transact(async (tx) => {
    const raw = await tx.get(`players/${uid}`);
    const p = economy.sanitizeProfile(raw, uid, now);
    economy.refresh(p, uid, now);
    const r = economy.claimWeek(p, places);
    if (r.ok) tx.set(`players/${uid}`, { ...p, _t: (raw && raw._t) || 0, _d: (raw && raw._d) || 0 });
    r.profile = p;
    r.uid = uid;
    return r;
  });
}

// Usernames are unique, ignoring capitals. names/{key} records who holds each one.
async function processSetName({ store, uid, nowMs, name }) {
  if (typeof name !== 'string') return { ok: false, error: 'name_length' };
  const now = Math.floor(nowMs / 1000);
  return store.transact(async (tx) => {
    const raw = await tx.get(`players/${uid}`);
    const key = economy.nameKey(name);
    const holder = await tx.get(`names/${key}`);
    const p = economy.sanitizeProfile(raw, uid, now);
    economy.refresh(p, uid, now);
    if (holder && holder.uid !== uid) return { ok: false, error: 'name_taken' };
    const oldKey = p.name_set > 0 ? economy.nameKey(p.name) : '';
    const r = economy.setName(p, name, now);
    if (!r.ok) return r;
    if (oldKey && oldKey !== key) tx.del(`names/${oldKey}`);
    tx.set(`names/${key}`, { uid, at: now });
    tx.set(`players/${uid}`, { ...p, _t: (raw && raw._t) || 0, _d: (raw && raw._d) || 0 });
    for (const mid of Object.keys(p.weekly.boards)) {
      tx.set(`${boardPath(p.weekly.week, mid)}/${uid}`, { name: p.name, points: p.weekly.boards[mid], level: p.level, at: now });
    }
    r.profile = p;
    r.uid = uid;
    return r;
  });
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
    const raw = await tx.get(`players/${uid}`);
    const p = economy.sanitizeProfile(raw, uid, now);
    let r;
    if (rec) {
      if (rec.uid !== uid) return { ok: false, error: 'already_used' };
      r = { ok: true, levels: [], achievements: [], missions_done: [], extra: 0, reward: 0, duplicate: true };
    } else {
      r = economy.grantPurchase(p, t.productId);
      tx.set(recPath, { uid, product_id: t.productId, coins: r.reward, environment: t.environment, at: now });
      tx.set(`players/${uid}`, { ...p, _t: (raw && raw._t) || 0, _d: (raw && raw._d) || 0 });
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
    if (r.ok) tx.set(`players/${uid}`, { ...p, _t: raw._t || 0, _d: raw._d || 0 });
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
        del: (path) => writes.push([path, null]),
      });
      for (const [path, data] of writes) {
        if (data === null) docs.delete(path);
        else docs.set(path, data);
      }
      return out;
    },
    async deletePlayer(uid) {
      const p = docs.get(`players/${uid}`);
      if (p && p.name_set > 0) docs.delete(`names/${economy.nameKey(p.name)}`);
      docs.delete(`players/${uid}`);
      docs.delete(`contacts/${uid}`);
      docs.delete(`phone_pending/${uid}`);
    },
    async read(path) {
      return docs.has(path) ? structuredClone(docs.get(path)) : null;
    },
    async topScores(coll, n) {
      return scoresIn(coll).sort((a, b) => b.points - a.points || a.at - b.at).slice(0, n);
    },
    async countAbove(coll, value) {
      return scoresIn(coll).filter((d) => d.points > value).length;
    },
    async countAll(coll) {
      return scoresIn(coll).length;
    },
    // Documents directly in a collection: where [[field, op, value]], orderBy [field, 'asc'|'desc'], limit.
    async query(coll, { where = [], orderBy = null, limit = 1000 } = {}) {
      let out = scoresIn(coll);
      for (const [field, op, value] of where) {
        out = out.filter((d) => (op === '>=' ? d[field] >= value : op === '<' ? d[field] < value : op === '>' ? d[field] > value : d[field] === value));
      }
      if (orderBy) {
        const [field, dir] = orderBy;
        out.sort((a, b) => ((a[field] > b[field] ? 1 : a[field] < b[field] ? -1 : 0) * (dir === 'desc' ? -1 : 1)));
      }
      return out.slice(0, limit);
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

module.exports = { processAction, processAdReward, processLeaderboard, processClaimWeek, processSetName, memoryStore, ACTIONS, LEADERBOARD_SIZE };
