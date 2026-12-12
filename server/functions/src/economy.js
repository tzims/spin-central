'use strict';
// Player economy. Line-for-line port of SpinCentral/scripts/core/economy.gd.
// test/parity.test.js replays scenarios recorded from the Godot version and expects identical profiles.

const volt = require('./volt');
const magma = require('./magma');
const { toInt, isObj, clamp } = volt;

const VERSION = 4;
const STARTING_COINS = 60000;
const DAY_SEC = 86400;
const WEEK_SEC = 604800;
// Rewards that grow with the player are counted in bet units (betUnit): see economy.gd.
const TOPUP_BETS = 40;
const TOPUP_MIN = 10000;
const TOPUP_COOLDOWN_SEC = 7200;
const TOPUP_COOLDOWN_NEW_SEC = 3600;
const TOPUP_NEW_LEVEL = 10;
const DAILY_BETS = [8, 10, 12, 15, 18, 22, 40];
const LEVEL_UP_BETS = 8;
// XP for levels 1-4 (short, to reach the Starter Mission); steeper from level 6 (mirrors economy.gd).
const EARLY_XP = [400, 900, 1500, 2200];
const WELCOME_SPIN = 6;
const WELCOME_GRID = [1, 6, 2, 6, 3, 4, 0, 5, 2, 1, 3, 6, 4, 6, 0];

const AD_BETS = 10;
const AD_DAILY_CAP = 5;
const PRODUCTS = [
  { id: 'sc.coins.40k', coins: 40000, name: 'Pocket', ref_price: '£0.99' },
  { id: 'sc.coins.140k', coins: 140000, name: 'Stack', ref_price: '£2.99' },
  { id: 'sc.coins.260k', coins: 260000, name: 'Bag', ref_price: '£4.99' },
  { id: 'sc.coins.600k', coins: 600000, name: 'Vault', ref_price: '£9.99' },
  { id: 'sc.coins.1400k', coins: 1400000, name: 'Reactor', ref_price: '£19.99' },
  { id: 'sc.starter', coins: 0, name: 'Starter pack', ref_price: '£1.99', starter: true },
];
const STARTER_BETS = 30;
const STARTER_TOKENS = 10;
// The Starter Mission: reach level 5, collected once.
const STARTER_MISSION_LEVEL = 5;
const STARTER_MISSION_COINS = 100000;
const STARTER_MISSION_TOKENS = 10; // free spins on Magma Vaults
const product = (id) => PRODUCTS.find((x) => x.id === id) || null;

// bets: the reward in bet units. machine: only progresses there, and only rolled once it's open.
const MISSION_POOL = [
  [
    { id: 'spins25', kind: 'spins', param: 0, target: 25, bets: 8 },
    { id: 'wins10', kind: 'wins', param: 0, target: 10, bets: 8 },
    { id: 'cluster5x3', kind: 'cluster', param: 5, target: 3, bets: 8, machine: 'volt_grid' },
    { id: 'magma30', kind: 'magma_spins', param: 0, target: 30, bets: 8, machine: 'magma_vaults' },
  ],
  [
    { id: 'mult4x2', kind: 'multiplier', param: 4, target: 2, bets: 15, machine: 'volt_grid' },
    { id: 'cores15', kind: 'cores', param: 0, target: 15, bets: 15 },
    { id: 'wild4', kind: 'wild', param: 0, target: 4, bets: 15 },
    { id: 'cluster7', kind: 'cluster', param: 7, target: 1, bets: 15, machine: 'volt_grid' },
    { id: 'big5x3', kind: 'bigwin', param: 5, target: 3, bets: 15 },
    { id: 'vaults12', kind: 'vaults', param: 0, target: 12, bets: 15, machine: 'magma_vaults' },
  ],
  [
    { id: 'big10', kind: 'bigwin', param: 10, target: 1, bets: 30 },
    { id: 'overload1', kind: 'overload', param: 0, target: 1, bets: 30 },
    { id: 'mult10', kind: 'multiplier', param: 10, target: 1, bets: 30, machine: 'volt_grid' },
    { id: 'wheel1', kind: 'wheel', param: 0, target: 1, bets: 30, machine: 'magma_vaults' },
  ],
];

const WEEKLY_POOL = [
  [
    { id: 'w_spins400', kind: 'spins', param: 0, target: 400, bets: 40 },
    { id: 'w_wins150', kind: 'wins', param: 0, target: 150, bets: 40 },
  ],
  [
    { id: 'w_feature3', kind: 'overload', param: 0, target: 3, bets: 70 },
    { id: 'w_big25', kind: 'bigwin', param: 25, target: 2, bets: 70 },
  ],
  [
    { id: 'w_club300', kind: 'club', param: 0, target: 300, bets: 100 },
    { id: 'w_gift10', kind: 'gift', param: 0, target: 10, bets: 100 },
    { id: 'w_big50', kind: 'bigwin', param: 50, target: 1, bets: 100 },
  ],
];

// Names, texts, tiers and icons live in economy.gd; the server needs the ids, rewards and totals.
const ACHIEVEMENTS = [
  { id: 'spins100', reward: 2000, stat: 'spins', need: 100 },
  { id: 'spins500', reward: 5000, stat: 'spins', need: 500 },
  { id: 'spins2500', reward: 20000, stat: 'spins', need: 2500 },
  { id: 'spins10k', reward: 75000, stat: 'spins', need: 10000 },
  { id: 'first_win', reward: 1000 },
  { id: 'win50x', reward: 7500 },
  { id: 'win250x', reward: 30000 },
  { id: 'win1000x', reward: 100000 },
  { id: 'won1m', reward: 10000, stat: 'total_won', need: 1000000 },
  { id: 'won25m', reward: 50000, stat: 'total_won', need: 25000000 },
  { id: 'cluster8', reward: 3000 },
  { id: 'mult10', reward: 4000 },
  { id: 'overload', reward: 5000 },
  { id: 'vaultlock', reward: 5000 },
  { id: 'features10', reward: 15000, stat: 'features', need: 10 },
  { id: 'features100', reward: 60000, stat: 'features', need: 100 },
  { id: 'level10', reward: 10000, stat: 'level', need: 10 },
  { id: 'level25', reward: 40000, stat: 'level', need: 25 },
  { id: 'level50', reward: 120000, stat: 'level', need: 50 },
  { id: 'streak7', reward: 10000, stat: 'best_streak', need: 7 },
  { id: 'streak30', reward: 50000, stat: 'best_streak', need: 30 },
  { id: 'styles5', reward: 20000, stat: 'styles', need: 5 },
  { id: 'weekly_all', reward: 15000 },
  { id: 'mastery5', reward: 15000, stat: 'mastery', need: 5 },
  { id: 'mastery10', reward: 150000, stat: 'mastery', need: 10 },
  { id: 'volt_legend', reward: 100000 },
  { id: 'magma_legend', reward: 100000 },
  { id: 'friend1', reward: 3000 },
  { id: 'gift10', reward: 10000, stat: 'gifts_sent', need: 10 },
  { id: 'gift100', reward: 40000, stat: 'gifts_sent', need: 100 },
  { id: 'club_join', reward: 3000 },
  { id: 'spinoff1', reward: 15000, stat: 'spinoff_wins', need: 1 },
  { id: 'spinoff10', reward: 60000, stat: 'spinoff_wins', need: 10 },
];

const BANNERS = [
  { id: 'night', level: 1 },
  { id: 'volt', level: 3 },
  { id: 'magma', level: 5 },
  { id: 'aurora', level: 12 },
  { id: 'galaxy', level: 20 },
  { id: 'royal', level: 1, achievement: 'level25' },
  { id: 'inferno', level: 1, achievement: 'win250x' },
  { id: 'grandmaster', level: 1, achievement: 'mastery10' },
  { id: 'crest', level: 1, club_rank: 2 },
  { id: 'champion', level: 1, club_rank: 4 },
  { id: 'legend', level: 1, club_rank: 6 },
];
const BANNER_BADGES = 3;
// Avatar frames and titles on the banner: same unlock rules as backgrounds, plus mastery [machine, level].
const FRAMES = [
  { id: 'basic', level: 1 }, { id: 'neon', level: 4 }, { id: 'gold', level: 10 }, { id: 'frost', level: 18 },
  { id: 'volt', level: 1, mastery: ['volt_grid', 5] }, { id: 'flame', level: 1, mastery: ['magma_vaults', 5] },
  { id: 'crown', level: 1, achievement: 'level25' }, { id: 'diamond', level: 1, achievement: 'win250x' },
  { id: 'club', level: 1, club_rank: 3 }, { id: 'halo', level: 1, club_rank: 6 },
];
// Profile pictures in the avatar circle: same unlock rules as frames.
const PICTURES = [
  { id: 'initial', level: 1 }, { id: 'ruby', level: 1 }, { id: 'emerald', level: 1 }, { id: 'amethyst', level: 2 },
  { id: 'sapphire', level: 3 }, { id: 'topaz', level: 4 }, { id: 'lantern', level: 5 }, { id: 'pickaxe', level: 7 },
  { id: 'cart', level: 10 }, { id: 'ember', level: 14 }, { id: 'rocket', level: 20 },
  { id: 'heart', level: 1, achievement: 'gift10' }, { id: 'vault', level: 1, achievement: 'vaultlock' },
  { id: 'diamond', level: 1, achievement: 'win250x' }, { id: 'crown', level: 1, achievement: 'level25' },
  { id: 'trophy', level: 1, achievement: 'spinoff1' },
  { id: 'volt_core', level: 1, mastery: ['volt_grid', 3] }, { id: 'magma_core', level: 1, mastery: ['magma_vaults', 3] },
  { id: 'shield', level: 1, club_rank: 2 },
];
const TITLES = [
  { id: 'newcomer', level: 1 }, { id: 'spinner', level: 3 }, { id: 'regular', level: 8 }, { id: 'high_roller', level: 15 },
  { id: 'veteran', level: 30 }, { id: 'living_legend', level: 50 },
  { id: 'lucky', level: 1, achievement: 'first_win' }, { id: 'sparky', level: 1, achievement: 'overload' },
  { id: 'safecracker', level: 1, achievement: 'vaultlock' }, { id: 'jackpot', level: 1, achievement: 'win250x' },
  { id: 'big_shot', level: 1, achievement: 'win1000x' }, { id: 'millionaire', level: 1, achievement: 'won1m' },
  { id: 'tycoon', level: 1, achievement: 'won25m' }, { id: 'devoted', level: 1, achievement: 'streak30' },
  { id: 'collector', level: 1, achievement: 'styles5' }, { id: 'generous', level: 1, achievement: 'gift100' },
  { id: 'team_player', level: 1, achievement: 'club_join' }, { id: 'champion', level: 1, achievement: 'spinoff1' },
  { id: 'dynasty', level: 1, achievement: 'spinoff10' },
  { id: 'volt_master', level: 1, mastery: ['volt_grid', 10] }, { id: 'vault_master', level: 1, mastery: ['magma_vaults', 10] },
];
const MASTERY_REWARDS = [
  { bets: 0, tokens: 0 }, { bets: 5, tokens: 0 }, { bets: 8, tokens: 5 }, { bets: 12, tokens: 0 },
  { bets: 16, tokens: 10 }, { bets: 20, tokens: 0 }, { bets: 25, tokens: 15 }, { bets: 30, tokens: 0 },
  { bets: 40, tokens: 20 }, { bets: 60, tokens: 30 },
];
const COUNT_TIERS_BELOW = 2;
const MASTERY_CHALLENGES = [
  { id: 'features', target: 50, coins: 100000, tokens: 15 },
  { id: 'big', target: 10, coins: 150000, tokens: 20 },
  { id: 'won', target: 5000000, coins: 250000, tokens: 25 },
];
const MASTERY_LEGEND = { volt_grid: 'volt_legend', magma_vaults: 'magma_legend' };
const TOKEN_MAX_BET_INDEX = 2;

// Gifts: paid by the game, the sender loses nothing (coins never pass between players).
const GIFT_BETS = 4;
const GIFT_SEND_CAP = 3; // people a player can send a gift to each day
const GIFT_OPEN_CAP = 8;
const FRIENDS_MAX = 50;

// Clubs and the weekly Club Spinoff (see economy.gd).
const CLUB_MAX = 20;
const CLUB_CREATE_COST = 50000;
// Joining a club opens at CLUB_LEVEL; starting one at CLUB_CREATE_LEVEL.
const CLUB_LEVEL = 5;
const CLUB_CREATE_LEVEL = 5;
const CLUB_REJOIN_SEC = 86400;
const SPINOFF_DAILY_CAP = 400;
const SPINOFF_MIN_POINTS = 150;
const SPINOFF_WIN = { bets: 25, xp: 1500 };
const SPINOFF_TAKE_PART = { bets: 8, xp: 400 };
const SPINOFF_CHESTS = [[2000, 5], [5000, 10], [10000, 20]];
const CLUB_XP_WIN = 1500;
const CLUB_XP_TAKE_PART = 500;
// Club treasury: members chip in their own coins; at the goal the club gets an XP boost for a week.
const CLUB_CHIP_IN_BETS = 20;
const CLUB_BOOST_GOAL = 25; // chip-ins
const CLUB_BOOST_SEC = 7 * 86400;
const CLUB_BOOST_XP = 10;
const CLUB_RANKS = [
  { name: 'Bronze', xp: 0, xp_bonus: 0 },
  { name: 'Silver', xp: 1000, xp_bonus: 2 },
  { name: 'Gold', xp: 2500, xp_bonus: 4 },
  { name: 'Platinum', xp: 5000, xp_bonus: 6 },
  { name: 'Diamond', xp: 8500, xp_bonus: 8 },
  { name: 'Master', xp: 13000, xp_bonus: 9 },
  { name: 'Legend', xp: 20000, xp_bonus: 10 },
];

// Weekly leaderboards: see economy.gd for the rules in words.
const MAX_BOARDS = 2;
const POINTS_PER_TIER = 10;
const PLAYABLE = ['volt_grid', 'magma_vaults'];
const MACHINE_LEVEL = { volt_grid: 1, magma_vaults: 5 };
const machineLevel = (id) => (Object.prototype.hasOwnProperty.call(MACHINE_LEVEL, id) ? MACHINE_LEVEL[id] : 999);
const BOARD_REWARDS = [
  { id: 'first', text: '#1', coins: 100000, xp: 10000 },
  { id: 'top5', text: '#2 to #5', coins: 50000, xp: 5000 },
  { id: 'top10', text: 'Top 10%', coins: 25000, xp: 2500 },
  { id: 'top25', text: 'Top 25%', coins: 12000, xp: 1500 },
  { id: 'top50', text: 'Top 50%', coins: 5000, xp: 750 },
  { id: 'entry', text: 'Everyone who scores', coins: 1500, xp: 250 },
];
const RIVALS_MAX = 30;
const REAL_PLAYERS_TARGET = 1000;
const RIVAL_TOP = 26000;

// Featured styles: buyable only in their week, at any level, for FEATURED_BETS bet units.
const FEATURED = ['carnival', 'haunted', 'candy'];
const FEATURED_BETS = 50;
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
  { id: 'abyss', level: 25, price: 1000000 },
  { id: 'storm', level: 30, price: 2000000 },
  { id: 'celestial', level: 40, price: 5000000 },
  { id: 'carnival', level: 1, price: 0, featured: true },
  { id: 'haunted', level: 1, price: 0, featured: true },
  { id: 'candy', level: 1, price: 0, featured: true },
  { id: 'club_ember', level: 1, price: 0, club_rank: 3 },
  { id: 'club_frost', level: 1, price: 0, club_rank: 5 },
  { id: 'club_legend', level: 1, price: 0, club_rank: 6 },
];
const cosmetic = (id) => COSMETICS.find((c) => c.id === id) || null;

const MASTERY_SPINS = [0, 50, 150, 400, 800, 1500, 2500, 4000, 6000, 9000];

const NAME_MIN = 3;
const NAME_MAX = 16;
const NAME_COOLDOWN_SEC = 7 * 86400;
// Word filter (mirrored in economy.gd): BLOCKED_WORDS anywhere, BLOCKED_WHOLE only as whole words;
// the NAME lists stop posing as staff and only apply to names and tags.
const BLOCKED_WORDS = ['fuck', 'fuk', 'cunt', 'nigg', 'nigr', 'fagg', 'bitch', 'whore', 'slut', 'rapist', 'nazi', 'hitler', 'twat', 'retard', 'kike', 'chink', 'porn', 'pussy', 'penis', 'vagina', 'shithead', 'dickhead', 'wanker'];
const BLOCKED_WHOLE = ['shit', 'shite', 'rape', 'wank', 'spic', 'cock', 'dick', 'anal', 'anus', 'paki', 'fag'];
const BLOCKED_NAME_WORDS = ['spincentral', 'moderator'];
const BLOCKED_NAME_WHOLE = ['admin', 'official', 'support', 'staff', 'mod'];
const SWAPS = { 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', 8: 'b', 9: 'g', '@': 'a', $: 's' };
function unswap(s) {
  let t = s;
  for (const [k, v] of Object.entries(SWAPS)) t = t.split(k).join(v);
  return t;
}
function hasBlocked(s, names) {
  const low = String(s).toLowerCase().replace(/[_.\-\t,!?]/g, ' ');
  const joined = unswap(low.split(' ').join(''));
  const subs = names ? BLOCKED_WORDS.concat(BLOCKED_NAME_WORDS) : BLOCKED_WORDS;
  if (subs.some((w) => joined.includes(w))) return true;
  const wholes = names ? BLOCKED_WHOLE.concat(BLOCKED_NAME_WHOLE) : BLOCKED_WHOLE;
  return low.split(' ').filter((p) => p !== '').some((p) => wholes.includes(unswap(p)));
}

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

const xpNeeded = (level) => (level <= EARLY_XP.length ? EARLY_XP[level - 1] : Math.round((400.0 * Math.pow(level, 1.8) * (1.0 + 0.12 * Math.max(0, level - 5))) / 50.0) * 50);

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

// Bet units: the bet one step below the biggest bet the level opens (see economy.gd).
const betUnit = (level) => volt.BETS[Math.max(0, unlockedBetIndex(level) - 1)];
const levelUpCoins = (level) => LEVEL_UP_BETS * volt.BETS[unlockedBetIndex(level)];
const topupAmount = (level) => Math.max(TOPUP_MIN, TOPUP_BETS * betUnit(level));
const topupCooldown = (level) => (level < TOPUP_NEW_LEVEL ? TOPUP_COOLDOWN_NEW_SEC : TOPUP_COOLDOWN_SEC);
const adReward = (level) => AD_BETS * betUnit(level);
const giftAmount = (level) => GIFT_BETS * betUnit(level);
const missionReward = (level, t) => (t.bets ?? 0) * betUnit(level);
const masteryCoins = (level, mastery) => MASTERY_REWARDS[mastery - 1].bets * betUnit(level);
const chipInAmount = (level) => CLUB_CHIP_IN_BETS * betUnit(level);
function packMultiplier(level) {
  if (level < 5) return 1;
  if (level < 10) return 2;
  if (level < 15) return 4;
  return 8;
}
const packCoins = (level, prod) => (prod.starter ? STARTER_BETS * betUnit(level) : prod.coins * packMultiplier(level));
const featuredStyle = (now) => FEATURED[weekOf(now) % FEATURED.length];
const stylePrice = (level, c) => (c.featured ? FEATURED_BETS * betUnit(level) : c.price);
const spinCounts = (level, mastery, betIndex) => betIndex >= unlockedBetIndex(level, mastery) - COUNT_TIERS_BELOW;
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
  if (hasBlocked(name, true)) return 'name_blocked';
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
  for (const pool of [MISSION_POOL, WEEKLY_POOL]) for (const tier of pool) for (const t of tier) if (t.id === id) return t;
  return null;
}

function rollWeekly(uid, week, inClub) {
  let s = ((stableHash(uid) + week * 104729) % 2147483646) + 1;
  const out = [];
  for (const tier of WEEKLY_POOL) {
    const options = tier.filter((t) => inClub || t.kind !== 'club');
    s = (s * 48271) % 2147483647;
    out.push({ id: options[s % options.length].id, progress: 0, claimed: false });
  }
  return out;
}

const banner = (id) => BANNERS.find((b) => b.id === id) || null;

function bannerUnlocked(p, id) {
  return lookUnlocked(p, banner(id));
}

const findLook = (list, id) => list.find((x) => x.id === id) || null;

// Whether a banner background, frame or title is open to this player.
function lookUnlocked(p, b) {
  if (!b || p.level < (b.level ?? 1)) return false;
  if (b.achievement && !p.achievements.includes(b.achievement)) return false;
  if (b.mastery && masteryLevel(machineSpins(p, b.mastery[0])) < b.mastery[1]) return false;
  return (b.club_rank ?? 0) <= p.club.best_rank;
}

function clubRank(clubXp) {
  let r = 0;
  for (let i = 0; i < CLUB_RANKS.length; i++) if (clubXp >= CLUB_RANKS[i].xp) r = i;
  return r;
}

const spinoffPoints = (betIndex) => betIndex + 1;
const tokens = (p, mid) => toInt(p.tokens[mid] ?? 0);

function masteryRecord(p, mid) {
  if (!isObj(p.mastery[mid])) p.mastery[mid] = { features: 0, big: 0, won: 0, levels: [], done: [] };
  return p.mastery[mid];
}

const achievement = (id) => ACHIEVEMENTS.find((a) => a.id === id) || null;

function rollMissions(uid, day, level = 1) {
  let s = ((stableHash(uid) + day * 7919) % 2147483646) + 1;
  const out = [];
  for (const tier of MISSION_POOL) {
    const options = tier.filter((t) => !t.machine || machineLevel(t.machine) <= level);
    s = (s * 48271) % 2147483647;
    out.push({ id: options[s % options.length].id, progress: 0, claimed: false });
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
    stats: { spins: 0, wins: 0, biggest_win: 0, total_won: 0, best_x100: 0, features: 0, gifts_sent: 0, spinoff_wins: 0, best_streak: 0 },
    weekly: { week: weekOf(now), boards: {} },
    last_week: { week: -1, boards: {}, claimed: true },
    name_set: 0,
    cosmetics: { owned: ['teal'], equipped: {} },
    daily: { streak: 0, last_day: -1, grace: -1 },
    welcome_done: false,
    starter_mission: false,
    missions: { day: -1, list: [] },
    achievements: [],
    last_topup: 0,
    ads: { day: -1, count: 0 },
    purchases: { count: 0, coins: 0, starter: false },
    social: newSocial(),
    banner: { bg: 'night', badges: [], frame: 'basic', title: 'newcomer', pic: 'initial' },
    mastery: {},
    tokens: {},
    weekly_missions: { week: -1, list: [] },
    gifts: { day: -1, sent: [], opened: 0 },
    club: newClubInfo(),
    spinoff: { week: weekOf(now), club: '', points: 0, day: -1, day_points: 0 },
    last_spinoff: { week: -1, club: '', points: 0, claimed: true },
  };
}

const newClubInfo = () => ({ id: '', name: '', tag: '', rank: 0, best_rank: 0, left_at: 0, boost_until: 0 });
const isClubId = (id) => typeof id === 'string' && /^[A-Za-z0-9_-]{1,40}$/.test(id);
const str = (v, maxLen) => (typeof v === 'string' ? v.slice(0, maxLen) : '');
const isNum = (v) => typeof v === 'number' && Number.isFinite(v);

function sanitizeMissionList(src) {
  const list = [];
  if (Array.isArray(src)) {
    for (const item of src) {
      if (isObj(item) && typeof item.id === 'string') {
        const t = missionTemplate(item.id);
        if (t) list.push({ id: item.id, progress: clamp(toInt(item.progress ?? 0), 0, t.target), claimed: Boolean(item.claimed ?? false) });
      }
    }
  }
  return list;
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
  if (isObj(d.daily)) p.daily = { streak: Math.max(0, toInt(d.daily.streak ?? 0)), last_day: toInt(d.daily.last_day ?? -1), grace: toInt(d.daily.grace ?? -1) };
  // players from before the welcome bonus never get it
  p.welcome_done = Boolean(d.welcome_done ?? true);
  p.starter_mission = Boolean(d.starter_mission ?? false);
  if (isObj(d.missions)) p.missions = { day: toInt(d.missions.day ?? -1), list: sanitizeMissionList(d.missions.list) };
  if (isObj(d.weekly_missions)) p.weekly_missions = { week: toInt(d.weekly_missions.week ?? -1), list: sanitizeMissionList(d.weekly_missions.list) };
  if (Array.isArray(d.achievements)) {
    for (const a of d.achievements) {
      if (typeof a === 'string' && achievement(a) && !p.achievements.includes(a)) p.achievements.push(a);
    }
  }
  p.last_topup = toInt(d.last_topup ?? 0);
  if (isObj(d.ads)) p.ads = { day: toInt(d.ads.day ?? -1), count: clamp(toInt(d.ads.count ?? 0), 0, AD_DAILY_CAP) };
  if (isObj(d.purchases)) p.purchases = { count: Math.max(0, toInt(d.purchases.count ?? 0)), coins: Math.max(0, toInt(d.purchases.coins ?? 0)), starter: Boolean(d.purchases.starter ?? false) };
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
  if (isObj(d.club)) {
    const cid = str(d.club.id, 40);
    const ok = isClubId(cid);
    const rank = clamp(toInt(d.club.rank ?? 0), 0, CLUB_RANKS.length - 1);
    p.club = {
      id: ok ? cid : '',
      name: ok ? str(d.club.name, 24) : '',
      tag: ok ? str(d.club.tag, 5) : '',
      rank: ok ? rank : 0,
      best_rank: clamp(Math.max(toInt(d.club.best_rank ?? 0), ok ? rank : 0), 0, CLUB_RANKS.length - 1),
      left_at: Math.max(0, toInt(d.club.left_at ?? 0)),
      boost_until: ok ? Math.max(0, toInt(d.club.boost_until ?? 0)) : 0,
    };
  }
  if (isObj(d.banner)) {
    const bg = str(d.banner.bg, 24);
    if (banner(bg)) p.banner.bg = bg;
    if (Array.isArray(d.banner.badges)) {
      for (const a of d.banner.badges) {
        if (typeof a === 'string' && p.achievements.includes(a) && !p.banner.badges.includes(a) && p.banner.badges.length < BANNER_BADGES) p.banner.badges.push(a);
      }
    }
    const fr = str(d.banner.frame, 24);
    if (findLook(FRAMES, fr)) p.banner.frame = fr;
    const ti = str(d.banner.title, 24);
    if (findLook(TITLES, ti)) p.banner.title = ti;
    const pc = str(d.banner.pic, 24);
    if (findLook(PICTURES, pc)) p.banner.pic = pc;
  }
  if (isObj(d.mastery)) {
    for (const mid of PLAYABLE) {
      const src = d.mastery[mid];
      if (!isObj(src)) continue;
      const rec = { features: Math.max(0, toInt(src.features ?? 0)), big: Math.max(0, toInt(src.big ?? 0)), won: Math.max(0, toInt(src.won ?? 0)), levels: [], done: [] };
      if (Array.isArray(src.levels)) {
        for (const lv of src.levels) {
          if (isNum(lv) && toInt(lv) >= 2 && toInt(lv) <= MASTERY_SPINS.length && !rec.levels.includes(toInt(lv))) rec.levels.push(toInt(lv));
        }
      }
      if (Array.isArray(src.done)) for (const ch of MASTERY_CHALLENGES) if (src.done.includes(ch.id)) rec.done.push(ch.id);
      p.mastery[mid] = rec;
    }
  }
  if (isObj(d.tokens)) for (const mid of PLAYABLE) if (toInt(d.tokens[mid] ?? 0) > 0) p.tokens[mid] = toInt(d.tokens[mid]);
  if (isObj(d.gifts)) {
    const sent = [];
    if (Array.isArray(d.gifts.sent)) {
      for (const u of d.gifts.sent) if (typeof u === 'string' && u.length <= 128 && sent.length < GIFT_SEND_CAP && !sent.includes(u)) sent.push(u);
    }
    p.gifts = { day: toInt(d.gifts.day ?? -1), sent, opened: clamp(toInt(d.gifts.opened ?? 0), 0, GIFT_OPEN_CAP) };
  }
  if (isObj(d.spinoff)) {
    const sc = str(d.spinoff.club, 40);
    p.spinoff = { week: toInt(d.spinoff.week ?? p.spinoff.week), club: isClubId(sc) ? sc : '', points: Math.max(0, toInt(d.spinoff.points ?? 0)), day: toInt(d.spinoff.day ?? -1), day_points: clamp(toInt(d.spinoff.day_points ?? 0), 0, SPINOFF_DAILY_CAP) };
  }
  if (isObj(d.last_spinoff)) {
    const lc = str(d.last_spinoff.club, 40);
    p.last_spinoff = { week: toInt(d.last_spinoff.week ?? -1), club: isClubId(lc) ? lc : '', points: Math.max(0, toInt(d.last_spinoff.points ?? 0)), claimed: Boolean(d.last_spinoff.claimed ?? true) };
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
  if (toInt(p.missions.day) !== day) p.missions = { day, list: rollMissions(uid, day, p.level) };
  const wk = weekOf(now);
  if (toInt(p.weekly.week) !== wk) {
    if (Object.keys(p.weekly.boards).length > 0) p.last_week = { week: toInt(p.weekly.week), boards: p.weekly.boards, claimed: false };
    p.weekly = { week: wk, boards: {} };
  }
  if (toInt(p.weekly_missions.week) !== wk) p.weekly_missions = { week: wk, list: rollWeekly(uid, wk, p.club.id !== '') };
  if (toInt(p.spinoff.week) !== wk) {
    if (toInt(p.spinoff.points) > 0 && p.spinoff.club !== '') p.last_spinoff = { week: toInt(p.spinoff.week), club: p.spinoff.club, points: toInt(p.spinoff.points), claimed: false };
    p.spinoff = { week: wk, club: p.club.id, points: 0, day: -1, day_points: 0 };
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

function achievementStat(p, stat) {
  switch (stat) {
    case 'level': return p.level;
    case 'styles': return p.cosmetics.owned.length;
    case 'mastery': {
      let best = 0;
      for (const mid of PLAYABLE) best = Math.max(best, masteryLevel(machineSpins(p, mid)));
      return best;
    }
    default: return toInt(p.stats[stat] ?? 0);
  }
}

function checkAchievements(p, res) {
  for (const a of ACHIEVEMENTS) {
    if (a.stat && !p.achievements.includes(a.id) && achievementStat(p, a.stat) >= a.need) grant(p, a.id, res);
  }
}

// Every level gained pays levelUpCoins (res.level_coins holds the total).
function addXp(p, amount, res) {
  p.xp += amount;
  while (p.xp >= xpNeeded(p.level)) {
    p.xp -= xpNeeded(p.level);
    p.level += 1;
    res.levels.push(p.level);
    const coins = levelUpCoins(p.level);
    p.coins += coins;
    res.level_coins = (res.level_coins ?? 0) + coins;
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
  checkAchievements(p, res);
  res.rewards = rewards;
  res.reward = coins;
  res.xp = xp;
  return res;
}

// ---------------------------------------------------------------- styles and names

function buyCosmetic(p, id, now) {
  const c = cosmetic(id);
  if (!c) return error('unknown_item');
  if (p.cosmetics.owned.includes(id)) return error('already_owned');
  if (p.level < c.level) return error('level_locked');
  if ((c.club_rank ?? 0) > p.club.best_rank) return error('club_rank_locked');
  if (c.featured && featuredStyle(now) !== id) return error('not_featured');
  const price = stylePrice(p.level, c);
  if (p.coins < price) return error('not_enough_coins');
  p.coins -= price;
  p.cosmetics.owned.push(id);
  const res = result();
  res.item = id;
  res.price = price;
  checkAchievements(p, res);
  return res;
}

// frame / title / pic: '' keeps the current one.
function setBanner(p, bg, badges, frame = '', title = '', pic = '') {
  if (!banner(bg)) return error('unknown_banner');
  if (!bannerUnlocked(p, bg)) return error('banner_locked');
  if (!Array.isArray(badges) || badges.length > BANNER_BADGES) return error('bad_badges');
  const list = [];
  for (const a of badges) {
    if (typeof a !== 'string' || !p.achievements.includes(a) || list.includes(a)) return error('bad_badges');
    list.push(a);
  }
  const curFrame = p.banner.frame ?? 'basic';
  const curTitle = p.banner.title ?? 'newcomer';
  if (frame === '') frame = curFrame;
  if (title === '') title = curTitle;
  const fr = findLook(FRAMES, frame);
  if (!fr) return error('unknown_frame');
  if (frame !== curFrame && !lookUnlocked(p, fr)) return error('frame_locked');
  const ti = findLook(TITLES, title);
  if (!ti) return error('unknown_title');
  if (title !== curTitle && !lookUnlocked(p, ti)) return error('title_locked');
  const curPic = p.banner.pic ?? 'initial';
  if (pic === '') pic = curPic;
  const pc = findLook(PICTURES, pic);
  if (!pc) return error('unknown_pic');
  if (pic !== curPic && !lookUnlocked(p, pc)) return error('pic_locked');
  p.banner = { bg, badges: list, frame, title, pic };
  return result();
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

// One missed day a week is forgiven; from day 8 on every day pays the day 7 reward.
function dailyStatus(p, now) {
  const day = dayOf(now);
  const last = toInt(p.daily.last_day);
  const streak = toInt(p.daily.streak);
  const available = last !== day;
  let nextStreak = streak;
  let saved = false;
  if (available) {
    if (last === day - 1) nextStreak = streak + 1;
    else if (last === day - 2 && streak > 0 && toInt(p.daily.grace ?? -1) !== weekOf(now)) {
      nextStreak = streak + 1;
      saved = true;
    } else nextStreak = 1;
  }
  const slot = Math.min(Math.max(nextStreak, 1), DAILY_BETS.length) - 1;
  return { available, streak, next_streak: nextStreak, slot, saved, reward: DAILY_BETS[slot] * betUnit(p.level), seconds_left: (day + 1) * DAY_SEC - now };
}

function claimDaily(p, now) {
  const st = dailyStatus(p, now);
  if (!st.available) return error('already_claimed');
  p.daily = { streak: st.next_streak, last_day: dayOf(now), grace: st.saved ? weekOf(now) : toInt(p.daily.grace ?? -1) };
  p.coins += st.reward;
  p.stats.best_streak = Math.max(p.stats.best_streak, st.next_streak);
  const res = result();
  res.reward = st.reward;
  res.streak = st.next_streak;
  checkAchievements(p, res);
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
    const reward = missionReward(p.level, t);
    p.coins += reward;
    const res = result();
    res.reward = reward;
    return res;
  }
  return error('unknown_mission');
}

function claimWeekly(p, id) {
  for (const m of p.weekly_missions.list) {
    if (m.id !== id) continue;
    const t = missionTemplate(id);
    if (m.claimed) return error('already_claimed');
    if (m.progress < t.target) return error('not_complete');
    m.claimed = true;
    const reward = missionReward(p.level, t);
    p.coins += reward;
    const res = result();
    res.reward = reward;
    if (p.weekly_missions.list.every((o) => o.claimed)) grant(p, 'weekly_all', res);
    return res;
  }
  return error('unknown_mission');
}

function bumpMissions(p, kind, amount, res) {
  for (const list of [p.missions.list, p.weekly_missions.list]) {
    for (const ms of list) {
      const t = missionTemplate(ms.id);
      if (ms.claimed || !t || t.kind !== kind || ms.progress >= t.target) continue;
      ms.progress = Math.min(t.target, ms.progress + amount);
      if (ms.progress >= t.target) res.missions_done.push(ms.id);
    }
  }
}

// ---------------------------------------------------------------- mastery

function claimMastery(p, machineId, level, challenge) {
  if (!PLAYABLE.includes(machineId)) return error('unknown_machine');
  const rec = masteryRecord(p, machineId);
  const res = result();
  let coins = 0;
  let toks = 0;
  if (challenge === '') {
    if (level < 2 || level > MASTERY_SPINS.length) return error('bad_level');
    if (masteryLevel(machineSpins(p, machineId)) < level) return error('not_complete');
    if (rec.levels.includes(level)) return error('already_claimed');
    rec.levels.push(level);
    coins = masteryCoins(p.level, level);
    toks = MASTERY_REWARDS[level - 1].tokens;
  } else {
    const ch = MASTERY_CHALLENGES.find((c) => c.id === challenge);
    if (!ch) return error('unknown_challenge');
    if (rec.done.includes(challenge)) return error('already_claimed');
    if (rec[challenge] < ch.target) return error('not_complete');
    rec.done.push(challenge);
    coins = ch.coins;
    toks = ch.tokens;
    if (rec.done.length === MASTERY_CHALLENGES.length) grant(p, MASTERY_LEGEND[machineId], res);
  }
  p.coins += coins;
  if (toks > 0) p.tokens[machineId] = tokens(p, machineId) + toks;
  res.reward = coins;
  res.tokens = toks;
  return res;
}

// ---------------------------------------------------------------- gifts

function rollGiftDay(p, now) {
  if (toInt(p.gifts.day) !== dayOf(now)) p.gifts = { day: dayOf(now), sent: [], opened: 0 };
}

function giftCheck(p, toUid, uid, now) {
  rollGiftDay(p, now);
  if (toUid === '' || toUid === uid) return 'bad_target';
  if (p.gifts.sent.includes(toUid)) return 'already_sent';
  if (p.gifts.sent.length >= GIFT_SEND_CAP) return 'gift_limit';
  return '';
}

function sendGift(p, toUid, uid, now) {
  const err = giftCheck(p, toUid, uid, now);
  if (err !== '') return error(err);
  p.gifts.sent.push(toUid);
  p.stats.gifts_sent += 1;
  const res = result();
  bumpMissions(p, 'gift', 1, res);
  checkAchievements(p, res);
  return res;
}

function openGifts(p, count, now) {
  rollGiftDay(p, now);
  const n = Math.min(Math.max(0, count), GIFT_OPEN_CAP - p.gifts.opened);
  if (count > 0 && n <= 0) return error('open_limit');
  p.gifts.opened += n;
  const each = giftAmount(p.level);
  p.coins += n * each;
  const res = result();
  res.opened = n;
  res.reward = n * each;
  return res;
}

// ---------------------------------------------------------------- club spinoff

function chestBets(clubPoints) {
  let b = 0;
  for (const c of SPINOFF_CHESTS) if (clubPoints >= c[0]) b += c[1];
  return b;
}

// outcome: { won, us: club points }. Members under SPINOFF_MIN_POINTS get nothing (res.too_few).
function claimSpinoff(p, outcome) {
  const ls = p.last_spinoff;
  if (ls.claimed || ls.points <= 0) return error('nothing_to_claim');
  const won = Boolean(isObj(outcome) && outcome.won);
  ls.claimed = true;
  const res = result();
  res.won = won;
  if (ls.points < SPINOFF_MIN_POINTS) {
    res.too_few = true;
    res.reward = 0;
    res.chest = 0;
    res.xp = 0;
    return res;
  }
  const r = won ? SPINOFF_WIN : SPINOFF_TAKE_PART;
  const unit = betUnit(p.level);
  const coins = r.bets * unit;
  const chest = chestBets(isObj(outcome) ? toInt(outcome.us ?? 0) : 0) * unit;
  p.coins += coins + chest;
  if (won) p.stats.spinoff_wins += 1;
  addXp(p, r.xp, res);
  checkAchievements(p, res);
  res.reward = coins + chest;
  res.chest = chest;
  res.xp = r.xp;
  return res;
}

// Takes the player's chip-in for their club's treasury (clubs.js adds it to the club).
function clubChipIn(p) {
  if (p.club.id === '') return error('not_in_club');
  const amount = chipInAmount(p.level);
  if (p.coins < amount) return error('not_enough_coins');
  p.coins -= amount;
  const res = result();
  res.amount = amount;
  return res;
}

const topupSecondsLeft = (p, now) => Math.max(0, toInt(p.last_topup) + topupCooldown(p.level) - now);

function claimTopup(p, now) {
  if (p.coins >= volt.BETS[0]) return error('not_needed');
  if (topupSecondsLeft(p, now) > 0) return error('cooldown');
  const amount = topupAmount(p.level);
  p.coins += amount;
  p.last_topup = now;
  const res = result();
  res.reward = amount;
  return res;
}

function claimStarterMission(p) {
  if (p.starter_mission) return error('already_claimed');
  if (p.level < STARTER_MISSION_LEVEL) return error('not_ready');
  p.starter_mission = true;
  p.coins += STARTER_MISSION_COINS;
  p.tokens[magma.MACHINE_ID] = tokens(p, magma.MACHINE_ID) + STARTER_MISSION_TOKENS;
  const res = result();
  res.reward = STARTER_MISSION_COINS;
  res.tokens = STARTER_MISSION_TOKENS;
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
  const reward = adReward(p.level);
  p.coins += reward;
  const res = result();
  res.reward = reward;
  return res;
}

function grantPurchase(p, productId) {
  const prod = product(productId);
  if (!prod) return error('unknown_product');
  const coins = packCoins(p.level, prod);
  const starter = Boolean(prod.starter);
  p.coins += coins;
  p.purchases = { count: toInt(p.purchases.count) + 1, coins: toInt(p.purchases.coins) + coins, starter: Boolean(p.purchases.starter) || starter };
  const res = result();
  if (starter) {
    p.tokens[volt.MACHINE_ID] = tokens(p, volt.MACHINE_ID) + STARTER_TOKENS;
    res.tokens = STARTER_TOKENS;
  }
  res.reward = coins;
  res.product_id = productId;
  return res;
}

// ---------------------------------------------------------------- spin

// forcedGrid (Volt Grid) and forcedSeed (Magma Vaults) are only for tests: the server never passes them.
// useToken plays the spin with a free-spin token (no cost, bet tier at most TOKEN_MAX_BET_INDEX).
function spin(p, machineId, betIndex, randInt, forcedGrid, now, forcedSeed = 0, useToken = false) {
  if (!PLAYABLE.includes(machineId)) return error('unknown_machine');
  if (p.level < machineLevel(machineId)) return error('machine_locked');
  if (!Number.isInteger(betIndex) || betIndex < 0 || betIndex >= volt.BETS.length) return error('bad_bet');
  const mastery = masteryLevel(machineSpins(p, machineId));
  if (betIndex > unlockedBetIndex(p.level, mastery)) return error('bet_locked');
  if (useToken) {
    if (tokens(p, machineId) <= 0) return error('no_tokens');
    betIndex = Math.min(betIndex, TOKEN_MAX_BET_INDEX);
  }
  const bet = volt.BETS[betIndex];
  // only bets near the player's top bet count towards mastery, board points and missions
  const counts = spinCounts(p.level, mastery, betIndex);
  let welcome = false;
  let r;
  if (machineId === magma.MACHINE_ID) {
    if (!isObj(p.machines[machineId])) p.machines[machineId] = { spins: 0, seed: 0 };
    const mm = p.machines[machineId];
    if (!useToken && p.coins < bet) return error('not_enough_coins');
    const seed = forcedSeed > 0 ? forcedSeed : randInt(2147483646) + 1;
    r = magma.spin(bet, seed);
    mm.seed = seed;
    if (counts) mm.spins = toInt(mm.spins ?? 0) + 1;
  } else {
    if (!isObj(p.machines[machineId])) p.machines[machineId] = { bets: {}, grid: [], spins: 0 };
    const m = p.machines[machineId];
    const key = String(bet);
    const state = volt.sanitizeState(m.bets[key]);
    if (useToken && state.free_spins > 0) return error('in_feature');
    if (state.free_spins === 0 && !useToken && p.coins < bet) return error('not_enough_coins');
    let grid = forcedGrid;
    if (!p.welcome_done && state.free_spins === 0 && !useToken && grid.length === 0 && p.stats.spins + 1 >= WELCOME_SPIN) {
      grid = WELCOME_GRID;
      welcome = true;
    }
    r = volt.spin(bet, state, randInt, grid);
    m.bets[key] = r.state;
    m.grid = r.grid;
    if (counts) m.spins = toInt(m.spins ?? 0) + 1;
    if (r.triggered) p.welcome_done = true;
  }
  const total = r.total_win;
  const paid = useToken ? 0 : r.cost;
  if (useToken) {
    p.tokens[machineId] = tokens(p, machineId) - 1;
    if (p.tokens[machineId] <= 0) delete p.tokens[machineId];
  }
  p.coins = p.coins - paid + total;

  const res = result();
  res.spin = r;
  res.token = useToken;
  res.bet = bet;
  res.counts = counts;
  if (welcome) res.welcome = true;
  let xp = Math.floor(paid / 10.0);
  let bonus = CLUB_RANKS[p.club.rank].xp_bonus;
  if (p.club.id !== '' && now < toInt(p.club.boost_until ?? 0)) bonus += CLUB_BOOST_XP;
  xp = Math.floor((xp * (100 + bonus)) / 100);
  addXp(p, xp, res);

  const stats = p.stats;
  stats.spins += 1;
  if (total > 0) stats.wins += 1;
  stats.total_won += total;
  stats.biggest_win = Math.max(stats.biggest_win, total);
  const x100 = Math.floor((total * 100.0) / bet);
  stats.best_x100 = Math.max(stats.best_x100, x100);
  if (r.triggered) stats.features += 1;
  res.points = 0;
  if (counts && Object.prototype.hasOwnProperty.call(p.weekly.boards, machineId)) {
    res.points = pointsForBet(betIndex);
    p.weekly.boards[machineId] += res.points;
  }

  const rec = masteryRecord(p, machineId);
  if (counts) {
    if (r.triggered) rec.features += 1;
    if (total >= bet * 50) rec.big += 1;
    rec.won += total;
  }

  res.club_points = 0;
  if (p.club.id !== '') {
    const so = p.spinoff;
    if (so.club !== p.club.id) {
      so.club = p.club.id;
      so.points = 0;
    }
    if (toInt(so.day) !== dayOf(now)) {
      so.day = dayOf(now);
      so.day_points = 0;
    }
    const pts = Math.min(spinoffPoints(betIndex), SPINOFF_DAILY_CAP - so.day_points);
    so.day_points += pts;
    so.points += pts;
    res.club_points = pts;
  }

  let hasWild = false;
  let maxSize = 0;
  let maxMult = 0;
  const clusters = r.clusters || [];
  for (const cl of clusters) {
    maxSize = Math.max(maxSize, cl.cells.length);
    maxMult = Math.max(maxMult, cl.multiplier);
    for (const i of cl.cells) if (r.grid[i] === volt.WILD) hasWild = true;
  }
  const isMagma = machineId === magma.MACHINE_ID;
  for (const l of r.lines || []) for (const i of l.cells) if (r.grid[i] === magma.WILD) hasWild = true;

  for (const list of [p.missions.list, p.weekly_missions.list]) {
    for (const ms of list) {
      const t = missionTemplate(ms.id);
      if (ms.claimed || !t || ms.progress >= t.target) continue;
      if (!counts && t.kind !== 'club') continue;
      let gain = 0;
      const param = t.param;
      switch (t.kind) {
        case 'spins': gain = 1; break;
        case 'wins': gain = total > 0 ? 1 : 0; break;
        case 'cluster': for (const cl of clusters) if (cl.cells.length >= param) gain += 1; break;
        case 'multiplier': for (const cl of clusters) if (cl.multiplier >= param) gain += 1; break;
        case 'cores': gain = isMagma ? toInt(r.wild_count ?? 0) : toInt(r.wilds ?? 0); break;
        case 'wild': gain = hasWild ? 1 : 0; break;
        case 'magma_spins': gain = isMagma ? 1 : 0; break;
        case 'vaults': gain = isMagma ? magma.countVaults(r.tiers) : 0; break;
        case 'wheel': gain = isMagma && Object.keys(r.wheel).length > 0 ? 1 : 0; break;
        case 'bigwin': gain = total >= bet * param ? 1 : 0; break;
        case 'overload': gain = r.triggered ? 1 : 0; break;
        case 'club': gain = res.club_points; break;
      }
      if (gain > 0) {
        ms.progress = Math.min(t.target, ms.progress + gain);
        if (ms.progress >= t.target) res.missions_done.push(ms.id);
      }
    }
  }

  if (total > 0) grant(p, 'first_win', res);
  if (maxSize >= 8) grant(p, 'cluster8', res);
  if (maxMult >= 10) grant(p, 'mult10', res);
  if (r.triggered) grant(p, machineId === magma.MACHINE_ID ? 'vaultlock' : 'overload', res);
  if (total >= bet * 50) grant(p, 'win50x', res);
  if (total >= bet * 250) grant(p, 'win250x', res);
  if (total >= bet * 1000) grant(p, 'win1000x', res);
  checkAchievements(p, res);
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
      return spin(p, String(args.machine ?? ''), betIndex, randInt, forced, now, forcedSeed, args.use_token === true);
    }
    case 'claim_daily':
      return claimDaily(p, now);
    case 'claim_mission':
      return claimMission(p, String(args.id ?? ''));
    case 'claim_weekly':
      return claimWeekly(p, String(args.id ?? ''));
    case 'claim_topup':
      return claimTopup(p, now);
    case 'claim_starter_mission':
      return claimStarterMission(p);
    case 'join_board':
      return joinBoard(p, String(args.machine ?? ''));
    case 'buy_cosmetic':
      return buyCosmetic(p, String(args.id ?? ''), now);
    case 'equip_cosmetic':
      return equipCosmetic(p, String(args.machine ?? ''), String(args.id ?? ''));
    case 'set_banner':
      return setBanner(p, String(args.bg ?? ''), args.badges, str(args.frame, 24), str(args.title, 24), str(args.pic, 24));
    case 'claim_mastery':
      return claimMastery(p, String(args.machine ?? ''), isNum(args.level) ? toInt(args.level) : 0, String(args.challenge ?? ''));
    default:
      return error('unknown_action');
  }
}
module.exports = {
  MAX_BOARDS, POINTS_PER_TIER, PLAYABLE, MACHINE_LEVEL, machineLevel, BOARD_REWARDS, RIVALS_MAX, REAL_PLAYERS_TARGET, COSMETICS, MASTERY_SPINS,
  ukOffset, weekStartsAt, weekEndsAt, masteryLevel, machineSpins, pointsForBet, rewardTier, checkName, nameKey,
  rivalCount, rivals, rivalPoints, joinBoard, claimWeek, buyCosmetic, equipCosmetic, setName, NAME_COOLDOWN_SEC,
  REFERRAL_BONUS, REFERRAL_CAP, REFERRAL_WINDOW_DAYS, REF_CODE_LEN, REF_CODE_CHARS, isRefCode,
  STARTING_COINS, DAY_SEC, DAILY_BETS, stableHash, dayOf, weekOf, xpNeeded, unlockedBetIndex, guestName,
  rollMissions, newProfile, sanitizeProfile, refresh, setBanner, dailyStatus, claimDaily, claimMission, claimTopup,
  claimStarterMission, STARTER_MISSION_LEVEL, STARTER_MISSION_COINS, STARTER_MISSION_TOKENS,
  topupSecondsLeft, spin, handle, AD_BETS, AD_DAILY_CAP, PRODUCTS, product, adsLeft, grantAdReward, grantPurchase,
  ACHIEVEMENTS, BANNERS, FRAMES, PICTURES, TITLES, CLUB_RANKS, CLUB_MAX, CLUB_CREATE_COST, CLUB_CREATE_LEVEL, CLUB_LEVEL, CLUB_REJOIN_SEC, CLUB_XP_WIN, CLUB_XP_TAKE_PART,
  SPINOFF_DAILY_CAP, GIFT_BETS, GIFT_SEND_CAP, GIFT_OPEN_CAP, FRIENDS_MAX, BLOCKED_WORDS, hasBlocked, isClubId, newClubInfo, clubRank,
  grant, checkAchievements, bumpMissions, giftCheck, sendGift, openGifts, claimSpinoff, rollWeekly, bannerUnlocked, achievement,
  betUnit, levelUpCoins, topupAmount, adReward, giftAmount, missionReward, packCoins, packMultiplier, featuredStyle, stylePrice,
  spinCounts, chestBets, clubChipIn, chipInAmount, STARTER_BETS, STARTER_TOKENS, WELCOME_SPIN, SPINOFF_MIN_POINTS, SPINOFF_CHESTS,
  SPINOFF_WIN, SPINOFF_TAKE_PART, CLUB_CHIP_IN_BETS, CLUB_BOOST_GOAL, CLUB_BOOST_SEC, CLUB_BOOST_XP, LEVEL_UP_BETS,
};
