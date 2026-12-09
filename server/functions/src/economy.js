'use strict';
// Player economy. Line-for-line port of SpinCentral/scripts/core/economy.gd.
// test/parity.test.js replays scenarios recorded from the Godot version and expects identical profiles.

const volt = require('./volt');
const { toInt, isObj, clamp } = volt;

const VERSION = 2;
const STARTING_COINS = 25000;
const TOPUP_AMOUNT = 10000;
const TOPUP_COOLDOWN_SEC = 7200;
const DAY_SEC = 86400;
const WEEK_SEC = 604800;
const DAILY_REWARDS = [2000, 3000, 4000, 5000, 6500, 8000, 15000];

const AD_REWARD = 2500;
const AD_DAILY_CAP = 5;
const PRODUCTS = [
  { id: 'sc.coins.40k', coins: 40000, name: 'Pocket', ref_price: '£0.99' },
  { id: 'sc.coins.140k', coins: 140000, name: 'Stack', ref_price: '£2.99' },
  { id: 'sc.coins.260k', coins: 260000, name: 'Bag', ref_price: '£4.99' },
  { id: 'sc.coins.600k', coins: 600000, name: 'Vault', ref_price: '£9.99' },
  { id: 'sc.coins.1400k', coins: 1400000, name: 'Reactor', ref_price: '£19.99' },
];
const product = (id) => PRODUCTS.find((x) => x.id === id) || null;

const MISSION_POOL = [
  [
    { id: 'spins25', kind: 'spins', param: 0, target: 25, reward: 2000 },
    { id: 'wins10', kind: 'wins', param: 0, target: 10, reward: 2000 },
    { id: 'cluster5x3', kind: 'cluster', param: 5, target: 3, reward: 2500 },
  ],
  [
    { id: 'mult4x2', kind: 'multiplier', param: 4, target: 2, reward: 4000 },
    { id: 'cores15', kind: 'cores', param: 0, target: 15, reward: 4000 },
    { id: 'wild4', kind: 'wild', param: 0, target: 4, reward: 3500 },
    { id: 'cluster7', kind: 'cluster', param: 7, target: 1, reward: 4000 },
  ],
  [
    { id: 'big10', kind: 'bigwin', param: 10, target: 1, reward: 7000 },
    { id: 'overload1', kind: 'overload', param: 0, target: 1, reward: 8000 },
    { id: 'mult10', kind: 'multiplier', param: 10, target: 1, reward: 7500 },
  ],
];

const ACHIEVEMENTS = [
  { id: 'first_win', reward: 1000 },
  { id: 'cluster8', reward: 3000 },
  { id: 'mult10', reward: 4000 },
  { id: 'overload', reward: 5000 },
  { id: 'win50x', reward: 7500 },
  { id: 'spins500', reward: 5000 },
  { id: 'level10', reward: 10000 },
  { id: 'streak7', reward: 10000 },
];

const ADJECTIVES = ['Neon', 'Volt', 'Pixel', 'Turbo', 'Cosmic', 'Electric', 'Lucky', 'Nova', 'Hyper', 'Static', 'Prism', 'Laser'];
const NOUNS = ['Fox', 'Comet', 'Spark', 'Orbit', 'Tiger', 'Falcon', 'Wave', 'Pulse', 'Rocket', 'Otter', 'Panda', 'Dragon'];

// ---------------------------------------------------------------- helpers

function stableHash(s) {
  let h = 7;
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 2147483647;
  return h;
}

const dayOf = (now) => Math.floor(now / DAY_SEC);
const weekOf = (now) => Math.floor((now + 3 * DAY_SEC) / WEEK_SEC);
const xpNeeded = (level) => Math.round((500.0 * Math.pow(level, 1.4)) / 50.0) * 50;

function unlockedBetIndex(level) {
  let m = 0;
  for (let i = 0; i < volt.BETS.length; i++) if (volt.BET_UNLOCK_LEVEL[i] <= level) m = i;
  return m;
}

function guestName(uid) {
  const h = stableHash(uid);
  return `${ADJECTIVES[h % 12]} ${NOUNS[Math.floor(h / 12) % 12]} ${100 + (Math.floor(h / 144) % 900)}`;
}

function missionTemplate(id) {
  for (const tier of MISSION_POOL) for (const t of tier) if (t.id === id) return t;
  return null;
}

const achievement = (id) => ACHIEVEMENTS.find((a) => a.id === id) || null;

function rollMissions(uid, day) {
  let s = ((stableHash(uid) + day * 7919) % 2147483646) + 1;
  const out = [];
  for (const tier of MISSION_POOL) {
    s = (s * 48271) % 2147483647;
    out.push({ id: tier[s % tier.length].id, progress: 0, claimed: false });
  }
  return out;
}

// ---------------------------------------------------------------- profile

function newProfile(uid, now) {
  return {
    v: VERSION,
    coins: STARTING_COINS,
    level: 1,
    xp: 0,
    name: guestName(uid),
    created: now,
    machines: {},
    stats: { spins: 0, wins: 0, biggest_win: 0, total_won: 0, best_x100: 0 },
    weekly: { week: weekOf(now), best_x100: 0 },
    daily: { streak: 0, last_day: -1 },
    missions: { day: -1, list: [] },
    achievements: [],
    last_topup: 0,
    ads: { day: -1, count: 0 },
    purchases: { count: 0, coins: 0 },
    social: newSocial(),
  };
}

// Phone link, offers opt-in and friend referrals (changed only by src/social.js).
const REFERRAL_BONUS = 50000;
const REFERRAL_CAP = 10;
const REFERRAL_WINDOW_DAYS = 7;
const REF_CODE_LEN = 6;
const REF_CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const newSocial = () => ({ phone_verified: false, phone_hash: '', marketing: false, ref_code: '', referred: false, invites: 0, ref_coins: 0 });
const isRefCode = (c) => typeof c === 'string' && c.length === REF_CODE_LEN && [...c].every((ch) => REF_CODE_CHARS.includes(ch));

function sanitizeProfile(d, uid, now) {
  const p = newProfile(uid, now);
  if (!isObj(d)) return p;
  p.coins = Math.max(0, toInt(d.coins ?? STARTING_COINS));
  p.level = clamp(toInt(d.level ?? 1), 1, 999);
  p.xp = Math.max(0, toInt(d.xp ?? 0));
  if (typeof d.name === 'string' && d.name.length > 0) p.name = d.name.slice(0, 24);
  p.created = toInt(d.created ?? now);
  if (isObj(d.machines) && isObj(d.machines[volt.MACHINE_ID])) {
    const src = d.machines[volt.MACHINE_ID];
    const m = { bets: {}, grid: volt.sanitizeGrid(src.grid) };
    if (isObj(src.bets)) {
      for (const b of volt.BETS) {
        if (Object.prototype.hasOwnProperty.call(src.bets, String(b))) m.bets[String(b)] = volt.sanitizeState(src.bets[String(b)]);
      }
    }
    p.machines[volt.MACHINE_ID] = m;
  }
  if (isObj(d.stats)) for (const k of Object.keys(p.stats)) p.stats[k] = Math.max(0, toInt(d.stats[k] ?? 0));
  if (isObj(d.weekly)) p.weekly = { week: toInt(d.weekly.week ?? 0), best_x100: Math.max(0, toInt(d.weekly.best_x100 ?? 0)) };
  if (isObj(d.daily)) p.daily = { streak: Math.max(0, toInt(d.daily.streak ?? 0)), last_day: toInt(d.daily.last_day ?? -1) };
  if (isObj(d.missions)) {
    const list = [];
    if (Array.isArray(d.missions.list)) {
      for (const item of d.missions.list) {
        if (isObj(item) && typeof item.id === 'string') {
          const t = missionTemplate(item.id);
          if (t) list.push({ id: item.id, progress: clamp(toInt(item.progress ?? 0), 0, t.target), claimed: Boolean(item.claimed ?? false) });
        }
      }
    }
    p.missions = { day: toInt(d.missions.day ?? -1), list };
  }
  if (Array.isArray(d.achievements)) {
    for (const a of d.achievements) {
      if (typeof a === 'string' && achievement(a) && !p.achievements.includes(a)) p.achievements.push(a);
    }
  }
  p.last_topup = toInt(d.last_topup ?? 0);
  if (isObj(d.ads)) p.ads = { day: toInt(d.ads.day ?? -1), count: clamp(toInt(d.ads.count ?? 0), 0, AD_DAILY_CAP) };
  if (isObj(d.purchases)) p.purchases = { count: Math.max(0, toInt(d.purchases.count ?? 0)), coins: Math.max(0, toInt(d.purchases.coins ?? 0)) };
  if (isObj(d.social)) {
    const s = d.social;
    p.social = {
      phone_verified: Boolean(s.phone_verified ?? false),
      phone_hash: typeof s.phone_hash === 'string' && /^[0-9a-f]{64}$/i.test(s.phone_hash) ? s.phone_hash : '',
      marketing: Boolean(s.marketing ?? false),
      ref_code: isRefCode(s.ref_code) ? s.ref_code : '',
      referred: Boolean(s.referred ?? false),
      invites: clamp(toInt(s.invites ?? 0), 0, REFERRAL_CAP),
      ref_coins: Math.max(0, toInt(s.ref_coins ?? 0)),
    };
  }
  return p;
}

function refresh(p, uid, now) {
  const day = dayOf(now);
  if (toInt(p.missions.day) !== day) p.missions = { day, list: rollMissions(uid, day) };
  const wk = weekOf(now);
  if (toInt(p.weekly.week) !== wk) p.weekly = { week: wk, best_x100: 0 };
}

const result = () => ({ ok: true, levels: [], achievements: [], missions_done: [], extra: 0 });
const error = (code) => ({ ok: false, error: code });

function grant(p, id, res) {
  if (p.achievements.includes(id)) return;
  const a = achievement(id);
  p.achievements.push(id);
  p.coins += a.reward;
  res.achievements.push(id);
  res.extra += a.reward;
}

function addXp(p, amount, res) {
  p.xp += amount;
  while (p.xp >= xpNeeded(p.level)) {
    p.xp -= xpNeeded(p.level);
    p.level += 1;
    res.levels.push(p.level);
  }
}

// ---------------------------------------------------------------- daily reward

function dailyStatus(p, now) {
  const day = dayOf(now);
  const last = toInt(p.daily.last_day);
  const streak = toInt(p.daily.streak);
  const available = last !== day;
  let nextStreak = streak;
  if (available) nextStreak = last === day - 1 ? streak + 1 : 1;
  const slot = (Math.max(nextStreak, 1) - 1) % DAILY_REWARDS.length;
  return { available, streak, next_streak: nextStreak, slot, reward: DAILY_REWARDS[slot], seconds_left: (day + 1) * DAY_SEC - now };
}

function claimDaily(p, now) {
  const st = dailyStatus(p, now);
  if (!st.available) return error('already_claimed');
  p.daily = { streak: st.next_streak, last_day: dayOf(now) };
  p.coins += st.reward;
  const res = result();
  res.reward = st.reward;
  res.streak = st.next_streak;
  if (st.next_streak >= 7) grant(p, 'streak7', res);
  return res;
}

// ---------------------------------------------------------------- missions and top-up

function claimMission(p, id) {
  for (const m of p.missions.list) {
    if (m.id !== id) continue;
    const t = missionTemplate(id);
    if (m.claimed) return error('already_claimed');
    if (m.progress < t.target) return error('not_complete');
    m.claimed = true;
    p.coins += t.reward;
    const res = result();
    res.reward = t.reward;
    return res;
  }
  return error('unknown_mission');
}

const topupSecondsLeft = (p, now) => Math.max(0, toInt(p.last_topup) + TOPUP_COOLDOWN_SEC - now);

function claimTopup(p, now) {
  if (p.coins >= volt.BETS[0]) return error('not_needed');
  if (topupSecondsLeft(p, now) > 0) return error('cooldown');
  p.coins += TOPUP_AMOUNT;
  p.last_topup = now;
  const res = result();
  res.reward = TOPUP_AMOUNT;
  return res;
}

// ---------------------------------------------------------------- ads and purchases
// Only called after Google (ad reward callback) or Apple (signed transaction) confirmed the event.

function adsLeft(p, now) {
  if (toInt(p.ads.day) !== dayOf(now)) return AD_DAILY_CAP;
  return Math.max(0, AD_DAILY_CAP - toInt(p.ads.count));
}

function grantAdReward(p, now) {
  if (adsLeft(p, now) <= 0) return error('ad_limit');
  const day = dayOf(now);
  const count = toInt(p.ads.day) === day ? toInt(p.ads.count) + 1 : 1;
  p.ads = { day, count };
  p.coins += AD_REWARD;
  const res = result();
  res.reward = AD_REWARD;
  return res;
}

function grantPurchase(p, productId) {
  const prod = product(productId);
  if (!prod) return error('unknown_product');
  p.coins += prod.coins;
  p.purchases = { count: toInt(p.purchases.count) + 1, coins: toInt(p.purchases.coins) + prod.coins };
  const res = result();
  res.reward = prod.coins;
  res.product_id = productId;
  return res;
}

// ---------------------------------------------------------------- spin

function spin(p, machineId, betIndex, randInt, forcedGrid, now) {
  if (machineId !== volt.MACHINE_ID) return error('unknown_machine');
  if (!Number.isInteger(betIndex) || betIndex < 0 || betIndex >= volt.BETS.length) return error('bad_bet');
  if (betIndex > unlockedBetIndex(p.level)) return error('bet_locked');
  const bet = volt.BETS[betIndex];
  if (!isObj(p.machines[machineId])) p.machines[machineId] = { bets: {}, grid: [] };
  const m = p.machines[machineId];
  const key = String(bet);
  const state = volt.sanitizeState(m.bets[key]);
  if (state.free_spins === 0 && p.coins < bet) return error('not_enough_coins');

  const r = volt.spin(bet, state, randInt, forcedGrid);
  const total = r.total_win;
  m.bets[key] = r.state;
  m.grid = r.grid;
  p.coins = p.coins - r.cost + total;

  const res = result();
  res.spin = r;
  addXp(p, Math.floor(r.cost / 10.0), res);

  const stats = p.stats;
  stats.spins += 1;
  if (total > 0) stats.wins += 1;
  stats.total_won += total;
  stats.biggest_win = Math.max(stats.biggest_win, total);
  const x100 = Math.floor((total * 100.0) / bet);
  stats.best_x100 = Math.max(stats.best_x100, x100);
  p.weekly.best_x100 = Math.max(p.weekly.best_x100, x100);

  const cells = new Set();
  let hasWild = false;
  let maxSize = 0;
  let maxMult = 0;
  for (const cl of r.clusters) {
    maxSize = Math.max(maxSize, cl.cells.length);
    maxMult = Math.max(maxMult, cl.multiplier);
    for (const i of cl.cells) {
      cells.add(i);
      if (r.grid[i] === volt.WILD) hasWild = true;
    }
  }

  for (const ms of p.missions.list) {
    const t = missionTemplate(ms.id);
    if (ms.claimed || !t || ms.progress >= t.target) continue;
    let gain = 0;
    const param = t.param;
    switch (t.kind) {
      case 'spins': gain = 1; break;
      case 'wins': gain = total > 0 ? 1 : 0; break;
      case 'cluster': for (const cl of r.clusters) if (cl.cells.length >= param) gain += 1; break;
      case 'multiplier': for (const cl of r.clusters) if (cl.multiplier >= param) gain += 1; break;
      case 'cores': gain = toInt(r.wilds); break;
      case 'wild': gain = hasWild ? 1 : 0; break;
      case 'bigwin': gain = total >= bet * param ? 1 : 0; break;
      case 'overload': gain = r.triggered ? 1 : 0; break;
    }
    if (gain > 0) {
      ms.progress = Math.min(t.target, ms.progress + gain);
      if (ms.progress >= t.target) res.missions_done.push(ms.id);
    }
  }

  if (total > 0) grant(p, 'first_win', res);
  if (maxSize >= 8) grant(p, 'cluster8', res);
  if (maxMult >= 10) grant(p, 'mult10', res);
  if (r.triggered) grant(p, 'overload', res);
  if (total >= bet * 50) grant(p, 'win50x', res);
  if (stats.spins >= 500) grant(p, 'spins500', res);
  if (p.level >= 10) grant(p, 'level10', res);
  return res;
}

// The server never accepts a forced grid: results always come from randInt.
function handle(action, p, args, uid, now, randInt, allowForcedGrid = false) {
  refresh(p, uid, now);
  switch (action) {
    case 'profile':
      return result();
    case 'spin': {
      const forced = allowForcedGrid && Array.isArray(args.forced_grid) ? volt.sanitizeGrid(args.forced_grid) : [];
      const betIndex = typeof args.bet_index === 'number' ? toInt(args.bet_index) : -1;
      return spin(p, String(args.machine ?? ''), betIndex, randInt, forced, now);
    }
    case 'claim_daily':
      return claimDaily(p, now);
    case 'claim_mission':
      return claimMission(p, String(args.id ?? ''));
    case 'claim_topup':
      return claimTopup(p, now);
    default:
      return error('unknown_action');
  }
}

module.exports = {
  REFERRAL_BONUS, REFERRAL_CAP, REFERRAL_WINDOW_DAYS, REF_CODE_LEN, REF_CODE_CHARS, isRefCode,
  STARTING_COINS, DAY_SEC, DAILY_REWARDS, stableHash, dayOf, weekOf, xpNeeded, unlockedBetIndex, guestName,
  rollMissions, newProfile, sanitizeProfile, refresh, dailyStatus, claimDaily, claimMission, claimTopup,
  topupSecondsLeft, spin, handle, AD_REWARD, AD_DAILY_CAP, PRODUCTS, product, adsLeft, grantAdReward, grantPurchase,
};
