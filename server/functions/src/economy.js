'use strict';
// Player economy. Line-for-line port of SpinCentral/scripts/core/economy.gd.
// test/parity.test.js replays scenarios recorded from the Godot version and expects identical profiles.

const volt = require('./volt');
const magma = require('./magma');
const { toInt, isObj, clamp } = volt;

const VERSION = 3;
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
  { id: 'vaultlock', reward: 5000 },
  { id: 'win50x', reward: 7500 },
  { id: 'spins500', reward: 5000 },
  { id: 'level10', reward: 10000 },
  { id: 'streak7', reward: 10000 },
];

// Weekly leaderboards: see economy.gd for the rules in words.
const MAX_BOARDS = 2;
const POINTS_PER_TIER = 10;
const PLAYABLE = ['volt_grid', 'magma_vaults'];
const MACHINE_LEVEL = { volt_grid: 1, magma_vaults: 5 };
const machineLevel = (id) => (Object.prototype.hasOwnProperty.call(MACHINE_LEVEL, id) ? MACHINE_LEVEL[id] : 999);
const BOARD_REWARDS = [
  { id: 'first', text: '#1', coins: 250000, xp: 10000 },
  { id: 'top5', text: '#2 to #5', coins: 100000, xp: 5000 },
  { id: 'top10', text: 'Top 10%', coins: 50000, xp: 2500 },
  { id: 'top25', text: 'Top 25%', coins: 25000, xp: 1500 },
  { id: 'top50', text: 'Top 50%', coins: 10000, xp: 750 },
  { id: 'entry', text: 'Everyone who scores', coins: 2500, xp: 250 },
];
const RIVALS_MAX = 30;
const REAL_PLAYERS_TARGET = 1000;
const RIVAL_TOP = 26000;

const COSMETICS = [
  { id: 'teal', level: 1, price: 0 },
  { id: 'crimson', level: 2, price: 25000 },
  { id: 'emerald', level: 4, price: 40000 },
  { id: 'violet', level: 6, price: 60000 },
  { id: 'gold', level: 8, price: 100000 },
  { id: 'rose', level: 10, price: 150000 },
  { id: 'arctic', level: 12, price: 200000 },
  { id: 'obsidian', level: 15, price: 300000 },
  { id: 'prismatic', level: 20, price: 500000 },
];
const cosmetic = (id) => COSMETICS.find((c) => c.id === id) || null;

const MASTERY_SPINS = [0, 50, 150, 400, 800, 1500, 2500, 4000, 6000, 9000];

const NAME_MIN = 3;
const NAME_MAX = 16;
const NAME_COOLDOWN_SEC = 7 * 86400;
const BLOCKED_WORDS = ['fuck', 'fuk', 'shit', 'cunt', 'nigg', 'nigr', 'fagg', 'faggot', 'bitch', 'whore', 'slut', 'rape', 'rapist', 'nazi', 'hitler', 'wank', 'twat', 'retard', 'kike', 'spic', 'chink', 'paki', 'porn', 'pussy', 'penis', 'vagina', 'cock', 'dick', 'anal', 'anus', 'admin', 'moderator', 'spincentral', 'official', 'support', 'staff'];

const ADJECTIVES = ['Neon', 'Volt', 'Pixel', 'Turbo', 'Cosmic', 'Electric', 'Lucky', 'Nova', 'Hyper', 'Static', 'Prism', 'Laser'];
const NOUNS = ['Fox', 'Comet', 'Spark', 'Orbit', 'Tiger', 'Falcon', 'Wave', 'Pulse', 'Rocket', 'Otter', 'Panda', 'Dragon'];

// ---------------------------------------------------------------- helpers

function stableHash(s) {
  let h = 7;
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 2147483647;
  return h;
}

const dayOf = (now) => Math.floor(now / DAY_SEC);

// UK time: weeks run Monday 00:00 to Monday 00:00 in London (BST aware).
function daysFromCivil(y, m, d) {
  const yy = y - (m <= 2 ? 1 : 0);
  const era = Math.floor(yy / 400);
  const yoe = yy - era * 400;
  const mp = (m + 9) % 12;
  const doy = Math.floor((153 * mp + 2) / 5) + d - 1;
  const doe = yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
  return era * 146097 + doe - 719468;
}

function yearOfDay(days) {
  const z = days + 719468;
  const era = Math.floor(z / 146097);
  const doe = z - era * 146097;
  const yoe = Math.floor((doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
  const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
  const mp = Math.floor((5 * doy + 2) / 153);
  const m = mp < 10 ? mp + 3 : mp - 9;
  return yoe + era * 400 + (m <= 2 ? 1 : 0);
}

function lastSunday(y, m) {
  const last = daysFromCivil(y, m + 1, 1) - 1;
  return last - ((last + 4) % 7);
}

function ukOffset(t) {
  const y = yearOfDay(Math.floor(t / DAY_SEC));
  const start = lastSunday(y, 3) * DAY_SEC + 3600;
  const end = lastSunday(y, 10) * DAY_SEC + 3600;
  return t >= start && t < end ? 3600 : 0;
}

const weekOf = (now) => Math.floor((Math.floor((now + ukOffset(now)) / DAY_SEC) + 3) / 7);
function weekStartsAt(week) {
  const local = (week * 7 - 3) * DAY_SEC;
  return local - ukOffset(local - 7200);
}
const weekEndsAt = (now) => weekStartsAt(weekOf(now) + 1);

const xpNeeded = (level) => Math.round((400.0 * Math.pow(level, 1.8)) / 50.0) * 50;

function masteryLevel(spins) {
  let lv = 0;
  for (const need of MASTERY_SPINS) if (spins >= need) lv += 1;
  return lv;
}

function unlockedBetIndex(level, mastery = 99) {
  let m = 0;
  for (let i = 0; i < volt.BETS.length; i++) if (volt.BET_UNLOCK_LEVEL[i] <= level && volt.BET_MASTERY[i] <= mastery) m = i;
  return m;
}

const machineSpins = (p, mid) => (isObj(p.machines[mid]) ? toInt(p.machines[mid].spins ?? 0) : 0);
const pointsForBet = (i) => POINTS_PER_TIER * (i + 1);

function rewardTier(rank, total) {
  if (rank < 1 || total < 1) return -1;
  if (rank === 1) return 0;
  if (rank <= 5) return 1;
  if (rank * 100 <= total * 10) return 2;
  if (rank * 100 <= total * 25) return 3;
  if (rank * 100 <= total * 50) return 4;
  return 5;
}

const NAME_CHARS = /^[A-Za-z][A-Za-z0-9_]*$/;
function checkName(name) {
  if (typeof name !== 'string' || name.length < NAME_MIN || name.length > NAME_MAX) return 'name_length';
  if (!NAME_CHARS.test(name)) return 'name_chars';
  let plain = name.toLowerCase().split('_').join('');
  const swaps = { 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', 8: 'b', 9: 'g' };
  for (const [k, v] of Object.entries(swaps)) plain = plain.split(k).join(v);
  for (const w of BLOCKED_WORDS) if (plain.includes(w)) return 'name_blocked';
  return '';
}
const nameKey = (name) => name.toLowerCase();

// Rivals: deterministic from week and machine, identical to the app's.
const lcg = (s) => (s * 48271) % 2147483647;
function rivalCount(players) {
  const p = clamp(toInt(players), 0, REAL_PLAYERS_TARGET);
  return Math.floor((RIVALS_MAX * (REAL_PLAYERS_TARGET - p) + Math.floor(REAL_PLAYERS_TARGET / 2)) / REAL_PLAYERS_TARGET);
}

function rivals(week, machineId, count) {
  const out = [];
  let s = ((stableHash(machineId) + week * 7919) % 2147483646) + 1;
  let top = RIVAL_TOP;
  for (let k = 0; k < count; k++) {
    s = lcg(s);
    const adj = ADJECTIVES[s % ADJECTIVES.length];
    s = lcg(s);
    const noun = NOUNS[s % NOUNS.length];
    s = lcg(s);
    const num = 10 + (s % 90);
    s = lcg(s);
    const final = Math.floor((top * (85 + (s % 31))) / 100);
    top = Math.floor((top * 84) / 100);
    s = lcg(s);
    const level = 2 + (s % 12) + Math.floor((count - k) / 2);
    const days = [];
    for (let d = 0; d < 7; d++) {
      s = lcg(s);
      days.push(1 + (s % 10));
    }
    out.push({ id: `rival${k}`, name: `${adj}${noun}${num}`, final, level, days });
  }
  return out;
}

function rivalPoints(r, week, now) {
  const start = weekStartsAt(week);
  if (now >= weekStartsAt(week + 1)) return r.final;
  const elapsed = Math.max(0, now - start);
  const day = Math.min(6, Math.floor(elapsed / DAY_SEC));
  const into = Math.min(DAY_SEC, elapsed - day * DAY_SEC);
  let total = 0;
  let before = 0;
  for (let d = 0; d < 7; d++) {
    total += r.days[d];
    if (d < day) before += r.days[d];
  }
  return Math.floor((r.final * (before * DAY_SEC + r.days[day] * into)) / (total * DAY_SEC));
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
    weekly: { week: weekOf(now), boards: {} },
    last_week: { week: -1, boards: {}, claimed: true },
    name_set: 0,
    cosmetics: { owned: ['teal'], equipped: {} },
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
    const m = { bets: {}, grid: volt.sanitizeGrid(src.grid), spins: Math.max(0, toInt(src.spins ?? 0)) };
    if (isObj(src.bets)) {
      for (const b of volt.BETS) {
        if (Object.prototype.hasOwnProperty.call(src.bets, String(b))) m.bets[String(b)] = volt.sanitizeState(src.bets[String(b)]);
      }
    }
    p.machines[volt.MACHINE_ID] = m;
  }
  if (isObj(d.machines) && isObj(d.machines[magma.MACHINE_ID])) {
    const msrc = d.machines[magma.MACHINE_ID];
    p.machines[magma.MACHINE_ID] = { spins: Math.max(0, toInt(msrc.spins ?? 0)), seed: clamp(toInt(msrc.seed ?? 0), 0, 2147483646) };
  }
  if (isObj(d.stats)) for (const k of Object.keys(p.stats)) p.stats[k] = Math.max(0, toInt(d.stats[k] ?? 0));
  if (isObj(d.weekly)) p.weekly = { week: toInt(d.weekly.week ?? 0), boards: sanitizeBoards(d.weekly.boards) };
  if (isObj(d.last_week)) p.last_week = { week: toInt(d.last_week.week ?? -1), boards: sanitizeBoards(d.last_week.boards), claimed: Boolean(d.last_week.claimed ?? true) };
  p.name_set = Math.max(0, toInt(d.name_set ?? 0));
  if (isObj(d.cosmetics)) {
    if (Array.isArray(d.cosmetics.owned)) {
      for (const id of d.cosmetics.owned) if (typeof id === 'string' && cosmetic(id) && !p.cosmetics.owned.includes(id)) p.cosmetics.owned.push(id);
    }
    if (isObj(d.cosmetics.equipped)) {
      for (const mid of PLAYABLE) {
        const e = d.cosmetics.equipped[mid];
        if (typeof e === 'string' && p.cosmetics.owned.includes(e)) p.cosmetics.equipped[mid] = e;
      }
    }
  }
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

function sanitizeBoards(b) {
  const out = {};
  if (!isObj(b)) return out;
  for (const mid of PLAYABLE) {
    if (Object.prototype.hasOwnProperty.call(b, mid) && Object.keys(out).length < MAX_BOARDS) out[mid] = Math.max(0, toInt(b[mid]));
  }
  return out;
}

function refresh(p, uid, now) {
  const day = dayOf(now);
  if (toInt(p.missions.day) !== day) p.missions = { day, list: rollMissions(uid, day) };
  const wk = weekOf(now);
  if (toInt(p.weekly.week) !== wk) {
    if (Object.keys(p.weekly.boards).length > 0) p.last_week = { week: toInt(p.weekly.week), boards: p.weekly.boards, claimed: false };
    p.weekly = { week: wk, boards: {} };
  }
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

// ---------------------------------------------------------------- leaderboards

function joinBoard(p, machineId) {
  if (!PLAYABLE.includes(machineId)) return error('unknown_machine');
  if (p.level < machineLevel(machineId)) return error('machine_locked');
  const boards = p.weekly.boards;
  if (!Object.prototype.hasOwnProperty.call(boards, machineId)) {
    if (Object.keys(boards).length >= MAX_BOARDS) return error('board_limit');
    boards[machineId] = 0;
  }
  const res = result();
  res.joined = machineId;
  return res;
}

// places: machine id -> { rank, total }, from everyone's final scores.
function claimWeek(p, places) {
  const lw = p.last_week;
  if (lw.claimed || Object.keys(lw.boards).length === 0) return error('nothing_to_claim');
  const res = result();
  const rewards = [];
  let coins = 0;
  let xp = 0;
  for (const mid of Object.keys(lw.boards).sort()) {
    const pts = toInt(lw.boards[mid]);
    const place = places[mid];
    if (pts <= 0 || !isObj(place)) continue;
    const tier = rewardTier(toInt(place.rank ?? 0), toInt(place.total ?? 0));
    if (tier < 0) continue;
    const r = BOARD_REWARDS[tier];
    rewards.push({ machine: mid, points: pts, rank: toInt(place.rank), total: toInt(place.total), tier, coins: r.coins, xp: r.xp });
    coins += r.coins;
    xp += r.xp;
  }
  lw.claimed = true;
  p.coins += coins;
  addXp(p, xp, res);
  if (p.level >= 10) grant(p, 'level10', res);
  res.rewards = rewards;
  res.reward = coins;
  res.xp = xp;
  return res;
}

// ---------------------------------------------------------------- styles and names

function buyCosmetic(p, id) {
  const c = cosmetic(id);
  if (!c) return error('unknown_item');
  if (p.cosmetics.owned.includes(id)) return error('already_owned');
  if (p.level < c.level) return error('level_locked');
  if (p.coins < c.price) return error('not_enough_coins');
  p.coins -= c.price;
  p.cosmetics.owned.push(id);
  const res = result();
  res.item = id;
  return res;
}

function equipCosmetic(p, machineId, id) {
  if (!PLAYABLE.includes(machineId)) return error('unknown_machine');
  if (!p.cosmetics.owned.includes(id)) return error('not_owned');
  p.cosmetics.equipped[machineId] = id;
  return result();
}

function setName(p, name, now) {
  const err = checkName(name);
  if (err !== '') return error(err);
  if (p.name_set > 0 && now - p.name_set < NAME_COOLDOWN_SEC && name !== p.name) return error('name_cooldown');
  p.name = name;
  p.name_set = now;
  return result();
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

// forcedGrid (Volt Grid) and forcedSeed (Magma Vaults) are only for tests: the server never passes them.
function spin(p, machineId, betIndex, randInt, forcedGrid, now, forcedSeed = 0) {
  if (!PLAYABLE.includes(machineId)) return error('unknown_machine');
  if (p.level < machineLevel(machineId)) return error('machine_locked');
  if (!Number.isInteger(betIndex) || betIndex < 0 || betIndex >= volt.BETS.length) return error('bad_bet');
  if (betIndex > unlockedBetIndex(p.level, masteryLevel(machineSpins(p, machineId)))) return error('bet_locked');
  const bet = volt.BETS[betIndex];
  let r;
  if (machineId === magma.MACHINE_ID) {
    if (!isObj(p.machines[machineId])) p.machines[machineId] = { spins: 0, seed: 0 };
    const mm = p.machines[machineId];
    if (p.coins < bet) return error('not_enough_coins');
    const seed = forcedSeed > 0 ? forcedSeed : randInt(2147483646) + 1;
    r = magma.spin(bet, seed);
    mm.seed = seed;
    mm.spins = toInt(mm.spins ?? 0) + 1;
  } else {
    if (!isObj(p.machines[machineId])) p.machines[machineId] = { bets: {}, grid: [], spins: 0 };
    const m = p.machines[machineId];
    const key = String(bet);
    const state = volt.sanitizeState(m.bets[key]);
    if (state.free_spins === 0 && p.coins < bet) return error('not_enough_coins');
    r = volt.spin(bet, state, randInt, forcedGrid);
    m.bets[key] = r.state;
    m.grid = r.grid;
    m.spins = toInt(m.spins ?? 0) + 1;
  }
  const total = r.total_win;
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
  res.points = 0;
  if (Object.prototype.hasOwnProperty.call(p.weekly.boards, machineId)) {
    res.points = pointsForBet(betIndex);
    p.weekly.boards[machineId] += res.points;
  }

  const cells = new Set();
  let hasWild = false;
  let maxSize = 0;
  let maxMult = 0;
  const clusters = r.clusters || [];
  for (const cl of clusters) {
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
      case 'cluster': for (const cl of clusters) if (cl.cells.length >= param) gain += 1; break;
      case 'multiplier': for (const cl of clusters) if (cl.multiplier >= param) gain += 1; break;
      case 'cores': gain = toInt(r.wilds ?? 0); break;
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
  if (r.triggered) grant(p, machineId === magma.MACHINE_ID ? 'vaultlock' : 'overload', res);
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
      const forcedSeed = allowForcedGrid && typeof args.forced_seed === 'number' ? toInt(args.forced_seed) : 0;
      return spin(p, String(args.machine ?? ''), betIndex, randInt, forced, now, forcedSeed);
    }
    case 'claim_daily':
      return claimDaily(p, now);
    case 'claim_mission':
      return claimMission(p, String(args.id ?? ''));
    case 'claim_topup':
      return claimTopup(p, now);
    case 'join_board':
      return joinBoard(p, String(args.machine ?? ''));
    case 'buy_cosmetic':
      return buyCosmetic(p, String(args.id ?? ''));
    case 'equip_cosmetic':
      return equipCosmetic(p, String(args.machine ?? ''), String(args.id ?? ''));
    default:
      return error('unknown_action');
  }
}

module.exports = {
  MAX_BOARDS, POINTS_PER_TIER, PLAYABLE, MACHINE_LEVEL, machineLevel, BOARD_REWARDS, RIVALS_MAX, REAL_PLAYERS_TARGET, COSMETICS, MASTERY_SPINS,
  ukOffset, weekStartsAt, weekEndsAt, masteryLevel, machineSpins, pointsForBet, rewardTier, checkName, nameKey,
  rivalCount, rivals, rivalPoints, joinBoard, claimWeek, buyCosmetic, equipCosmetic, setName, NAME_COOLDOWN_SEC,
  REFERRAL_BONUS, REFERRAL_CAP, REFERRAL_WINDOW_DAYS, REF_CODE_LEN, REF_CODE_CHARS, isRefCode,
  STARTING_COINS, DAY_SEC, DAILY_REWARDS, stableHash, dayOf, weekOf, xpNeeded, unlockedBetIndex, guestName,
  rollMissions, newProfile, sanitizeProfile, refresh, dailyStatus, claimDaily, claimMission, claimTopup,
  topupSecondsLeft, spin, handle, AD_REWARD, AD_DAILY_CAP, PRODUCTS, product, adsLeft, grantAdReward, grantPurchase,
};
