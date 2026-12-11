'use strict';
// Friends, gifts, clubs, club chat and the weekly Club Spinoff.
//
// Firestore layout:
//   friends/{uid}                         { list: {uid: {at}}, incoming: {uid: {at}}, outgoing: {uid: {at}} }
//   gifts/{uid}                           { inbox: [{from, name, at}] }   gifts waiting to be opened
//   clubs/{cid}                           club settings, members (role, name, level), requests, invites,
//                                         xp, rank, wins, losses, settled (last settled Spinoff week), last_result
//   clubs/{cid}/chat/{id}                 { at, uid, name, kind: 'msg'|'event', text }
//   club_names/{lower-case name}          { cid }  (club names are unique)
//   club_invites/{uid}                    { list: {cid: {name, tag, from, at}} }
//   spinoffs/{week}_{cid}/members/{uid}   { name, points }  each member writes only their own doc (no contention)
//   spinoff_pairs/{week}_{cid}            { opp: cid | '', bot: {name, tag, final, days} | null, at }
//   spinoff_queue/{week}                  { waiting: cid, at }  a club waiting for an opponent
//   reports/{id}                          chat messages players reported, for review
//
// Fairness: Spinoff points come only from playing (economy.spinoffPoints: bet tier + 1 per spin,
// capped per member per day), never from winning. A club with no real opponent after
// PAIR_WAIT_SEC plays a computer club sized to its own member count.
//
// Gifts never move coins between players: the game pays for each one (economy.sendGift/openGifts).

const crypto = require('node:crypto');
const economy = require('./economy');
const { toInt, isObj, clamp } = require('./volt');

const CLUB_ACTIONS = new Set([
  'friends', 'friend_request', 'friend_respond', 'friend_remove', 'player_card',
  'gift_send', 'gifts', 'gift_open',
  'clubs_browse', 'clubs_top', 'club_create', 'club_join', 'club_leave', 'club_info', 'club_update',
  'club_member', 'club_request', 'club_invite', 'my_invites', 'club_chat', 'club_chat_send', 'club_report', 'claim_spinoff', 'club_chip_in',
]);

const EMBLEMS = 12;
const COLORS = 10;
const JOIN_MODES = ['open', 'request', 'invite'];
const CHAT_MAX = 140;
const CHAT_GAP_MS = 2000;
const CHAT_SHOWN = 50;
const PAIR_WAIT_SEC = 6 * 3600;
const BOT_PER_MEMBER = 600;
const GIFT_INBOX_MAX = 50;
const GIFT_KEEP_SEC = 7 * economy.DAY_SEC;
const BIG_WIN_X = 25; // wins this many times the bet are shared in club chat

const fail = (error) => ({ ok: false, error });
const nowSec = (ms) => Math.floor(ms / 1000);
const pathP = (uid) => `players/${uid}`;
const keep = (raw) => ({ _t: (raw && raw._t) || 0, _d: (raw && raw._d) || 0, _c: (raw && raw._c) || 0 });

// ---------------------------------------------------------------- rules (mirrored in club_rules.gd)

function plain(s) {
  let t = s.toLowerCase().replace(/[\s_.\-]/g, '');
  const swaps = { 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', 8: 'b', 9: 'g', '@': 'a', $: 's' };
  for (const [k, v] of Object.entries(swaps)) t = t.split(k).join(v);
  return t;
}
const blocked = (s) => economy.BLOCKED_WORDS.some((w) => plain(s).includes(w));

function checkClubName(name) {
  if (typeof name !== 'string' || name.trim() !== name || name.length < 3 || name.length > 20) return 'club_name_length';
  if (!/^[A-Za-z0-9][A-Za-z0-9 ]*$/.test(name) || name.includes('  ')) return 'club_name_chars';
  if (blocked(name)) return 'club_name_blocked';
  return '';
}

function checkTag(tag) {
  if (typeof tag !== 'string' || !/^[A-Z0-9]{2,5}$/.test(tag)) return 'club_tag';
  if (blocked(tag)) return 'club_tag_blocked';
  return '';
}

function checkText(text, max) {
  if (typeof text !== 'string') return 'text';
  const t = text.trim();
  if (t.length > max) return 'text_length';
  if (/[\u0000-\u001f]/.test(t)) return 'text';
  if (blocked(t)) return 'text_blocked';
  return '';
}

// What each role may do to another member.
function can(role, op, targetRole) {
  if (role === 'owner') return op !== 'transfer' || targetRole !== 'owner';
  if (role === 'officer') return (op === 'kick' && targetRole === 'member') || op === 'accept' || op === 'invite';
  return false;
}

const lcg = (s) => (s * 48271) % 2147483647;

// A computer club for clubs with no real opponent. Its score scales with the club's own size.
function botOpponent(week, cid, members) {
  let s = ((economy.stableHash(cid) + week * 7919) % 2147483646) + 1;
  const ADJ = ['Neon', 'Volt', 'Pixel', 'Turbo', 'Cosmic', 'Electric', 'Lucky', 'Nova', 'Hyper', 'Static', 'Prism', 'Laser'];
  const NOUN = ['Foxes', 'Comets', 'Sparks', 'Orbits', 'Tigers', 'Falcons', 'Waves', 'Pulses', 'Rockets', 'Otters', 'Pandas', 'Dragons'];
  s = lcg(s);
  const adj = ADJ[s % ADJ.length];
  s = lcg(s);
  const noun = NOUN[s % NOUN.length];
  s = lcg(s);
  const final = Math.floor((Math.max(1, members) * BOT_PER_MEMBER * (80 + (s % 41))) / 100);
  const days = [];
  for (let d = 0; d < 7; d++) {
    s = lcg(s);
    days.push(1 + (s % 10));
  }
  return { name: `${adj} ${noun}`, tag: (adj.slice(0, 2) + noun.slice(0, 2)).toUpperCase(), final, days };
}

const botPoints = (bot, week, now) => economy.rivalPoints({ final: bot.final, days: bot.days }, week, now);

// ---------------------------------------------------------------- helpers

function publicCard(uid, raw, now) {
  const p = economy.sanitizeProfile(raw, uid, now);
  const mastery = {};
  for (const mid of economy.PLAYABLE) mastery[mid] = economy.masteryLevel(economy.machineSpins(p, mid));
  return {
    uid,
    name: p.name,
    level: p.level,
    banner: p.banner,
    club: p.club.id ? { id: p.club.id, name: p.club.name, tag: p.club.tag, rank: p.club.rank } : null,
    achievements: p.achievements.length,
    mastery,
    spins: p.stats.spins,
    biggest_win: p.stats.biggest_win,
    seen: Math.floor(((raw && raw._t) || 0) / 1000),
  };
}

function clubPublic(cid, c) {
  return {
    id: cid, name: c.name, tag: c.tag, emblem: c.emblem, color: c.color, desc: c.desc, join: c.join, min_level: c.min_level,
    members: Object.keys(c.members || {}).length, max: economy.CLUB_MAX, xp: c.xp, rank: c.rank, wins: c.wins, losses: c.losses,
    treasury: toInt(c.treasury ?? 0), boost_goal: economy.CLUB_BOOST_GOAL, boost_until: toInt(c.boost_until ?? 0), boost_xp: economy.CLUB_BOOST_XP,
  };
}

function clubInfoFor(cid, c, rankBefore = -1) {
  return { id: cid, name: c.name, tag: c.tag, rank: c.rank, best_rank: Math.max(c.rank, rankBefore), boost_until: toInt(c.boost_until ?? 0) };
}

function newCid(randInt) {
  const chars = 'abcdefghijkmnpqrstuvwxyz23456789';
  let s = 'c';
  for (let i = 0; i < 11; i++) s += chars[randInt(chars.length)];
  return s;
}

function chatEvent(tx, cid, nowMs, uid, name, text) {
  tx.set(`clubs/${cid}/chat/${nowMs}_${uid.slice(0, 8)}_e`, { at: nowMs, uid, name, kind: 'event', text });
}

async function sumPoints(store, week, cid) {
  const docs = await store.query(`spinoffs/${week}_${cid}/members`, {});
  const members = {};
  let total = 0;
  for (const d of docs) {
    const pts = Math.max(0, toInt(d.points));
    members[d.id] = { name: String(d.name || ''), points: pts };
    total += pts;
  }
  return { total, members };
}

// Saves a profile read inside a transaction, keeping the server's own fields.
const saveP = (tx, uid, p, raw) => tx.set(pathP(uid), { ...p, ...keep(raw) });

// ---------------------------------------------------------------- spinoff pairing and results

// Finds this week's opponent, pairing with a waiting club or (after a wait) a computer club.
async function ensurePair(store, week, cid, members, now) {
  return store.transact(async (tx) => {
    const mine = await tx.get(`spinoff_pairs/${week}_${cid}`);
    if (mine) return mine;
    const q = (await tx.get(`spinoff_queue/${week}`)) || {};
    if (q.waiting && q.waiting !== cid) {
      const theirs = await tx.get(`spinoff_pairs/${week}_${q.waiting}`);
      if (!theirs) {
        const a = { opp: q.waiting, bot: null, at: now };
        tx.set(`spinoff_pairs/${week}_${cid}`, a);
        tx.set(`spinoff_pairs/${week}_${q.waiting}`, { opp: cid, bot: null, at: now });
        tx.set(`spinoff_queue/${week}`, { waiting: '', at: now });
        return a;
      }
    }
    if (q.waiting === cid && now - toInt(q.at) >= PAIR_WAIT_SEC) {
      const b = { opp: '', bot: botOpponent(week, cid, members), at: now };
      tx.set(`spinoff_pairs/${week}_${cid}`, b);
      tx.set(`spinoff_queue/${week}`, { waiting: '', at: now });
      return b;
    }
    if (!q.waiting) tx.set(`spinoff_queue/${week}`, { waiting: cid, at: now });
    return null; // still looking
  });
}

// Settles last week's Spinoff for a club once: club XP, rank, wins and the result members claim.
async function settle(store, cid, now) {
  const week = economy.weekOf(now) - 1;
  const c0 = await store.read(`clubs/${cid}`);
  if (!c0 || toInt(c0.settled) >= week) return c0;
  const us = await sumPoints(store, week, cid);
  const pair = await store.read(`spinoff_pairs/${week}_${cid}`);
  const size = Object.keys(c0.members || {}).length;
  let them = 0;
  let opp = null;
  if (pair && pair.opp) {
    them = (await sumPoints(store, week, pair.opp)).total;
    const oc = await store.read(`clubs/${pair.opp}`);
    opp = { name: oc ? oc.name : 'A rival club', tag: oc ? oc.tag : '', bot: false };
  } else {
    const bot = pair && pair.bot ? pair.bot : botOpponent(week, cid, size);
    them = bot.final;
    opp = { name: bot.name, tag: bot.tag, bot: true };
  }
  return store.transact(async (tx) => {
    const c = await tx.get(`clubs/${cid}`);
    if (!c || toInt(c.settled) >= week) return c;
    const took = us.total > 0;
    const won = took && us.total > them;
    const xp = !took ? 0 : won ? economy.CLUB_XP_WIN : economy.CLUB_XP_TAKE_PART;
    c.xp = toInt(c.xp) + xp;
    const before = toInt(c.rank);
    c.rank = economy.clubRank(c.xp);
    if (won) c.wins = toInt(c.wins) + 1;
    else if (took) c.losses = toInt(c.losses) + 1;
    c.settled = week;
    c.last_result = { week, us: us.total, them, opp, won, xp, took_part: took };
    tx.set(`clubs/${cid}`, c);
    if (took) {
      const msg = won ? `Spinoff won ${us.total} to ${them} against ${opp.name}! +${xp} club XP` : `Spinoff lost ${us.total} to ${them} against ${opp.name}. +${xp} club XP`;
      chatEvent(tx, cid, now * 1000, 'club', c.name, msg);
      if (c.rank > before) chatEvent(tx, cid, now * 1000 + 1, 'club', c.name, `The club reached ${economy.CLUB_RANKS[c.rank].name} rank!`);
    }
    return c;
  });
}

// ---------------------------------------------------------------- actions

async function processClubs({ store, uid, action, args, nowMs, randInt }) {
  const now = nowSec(nowMs);
  const week = economy.weekOf(now);

  // ---- friends
  if (action === 'friends') {
    const f = (await store.read(`friends/${uid}`)) || {};
    const ids = [...Object.keys(f.list || {}), ...Object.keys(f.incoming || {}), ...Object.keys(f.outgoing || {})];
    const raws = await Promise.all(ids.map((id) => store.read(pathP(id))));
    const cards = {};
    ids.forEach((id, i) => { if (raws[i]) cards[id] = publicCard(id, raws[i], now); });
    const pick = (o) => Object.keys(o || {}).filter((id) => cards[id]).map((id) => cards[id]);
    const me = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    economy.refresh(me, uid, now);
    economy.giftCheck(me, '', uid, now); // rolls the gift day over
    return { ok: true, friends: pick(f.list), incoming: pick(f.incoming), outgoing: pick(f.outgoing), gifted: me.gifts.sent, gifts_left: economy.GIFT_SEND_CAP - me.gifts.sent.length, max: economy.FRIENDS_MAX };
  }

  if (action === 'friend_request') {
    if (typeof args.name !== 'string') return fail('no_player');
    const holder = await store.read(`names/${economy.nameKey(args.name.trim())}`);
    if (!holder) return fail('no_player');
    const to = holder.uid;
    if (to === uid) return fail('own_name');
    return store.transact(async (tx) => {
      const mine = (await tx.get(`friends/${uid}`)) || { list: {}, incoming: {}, outgoing: {} };
      const theirs = (await tx.get(`friends/${to}`)) || { list: {}, incoming: {}, outgoing: {} };
      const raw = await tx.get(pathP(uid));
      const rawTo = await tx.get(pathP(to));
      if (!raw || !rawTo) return fail('no_player');
      for (const o of [mine, theirs]) for (const k of ['list', 'incoming', 'outgoing']) o[k] = o[k] || {};
      if (mine.list[to]) return fail('already_friends');
      if (Object.keys(mine.list).length >= economy.FRIENDS_MAX) return fail('friends_full');
      if (Object.keys(theirs.list).length >= economy.FRIENDS_MAX) return fail('their_friends_full');
      if (mine.incoming[to]) return befriend(tx, uid, to, mine, theirs, raw, rawTo, now);
      if (Object.keys(theirs.incoming).length >= economy.FRIENDS_MAX) return fail('their_requests_full');
      mine.outgoing[to] = { at: now };
      theirs.incoming[uid] = { at: now };
      tx.set(`friends/${uid}`, mine);
      tx.set(`friends/${to}`, theirs);
      return { ok: true, sent: true };
    });
  }

  if (action === 'friend_respond' || action === 'friend_remove') {
    const other = String(args.uid ?? '');
    if (!other || other === uid) return fail('no_player');
    return store.transact(async (tx) => {
      const mine = (await tx.get(`friends/${uid}`)) || {};
      const theirs = (await tx.get(`friends/${other}`)) || {};
      for (const o of [mine, theirs]) for (const k of ['list', 'incoming', 'outgoing']) o[k] = o[k] || {};
      if (action === 'friend_respond' && args.accept === true) {
        if (!mine.incoming[other]) return fail('no_request');
        if (Object.keys(mine.list).length >= economy.FRIENDS_MAX) return fail('friends_full');
        const raw = await tx.get(pathP(uid));
        const rawTo = await tx.get(pathP(other));
        if (!raw || !rawTo) return fail('no_player');
        return befriend(tx, uid, other, mine, theirs, raw, rawTo, now);
      }
      delete mine.list[other];
      delete mine.incoming[other];
      delete mine.outgoing[other];
      delete theirs.list[uid];
      delete theirs.incoming[uid];
      delete theirs.outgoing[uid];
      tx.set(`friends/${uid}`, mine);
      tx.set(`friends/${other}`, theirs);
      return { ok: true };
    });
  }

  if (action === 'player_card') {
    const id = String(args.uid ?? '');
    const raw = id ? await store.read(pathP(id)) : null;
    if (!raw) return fail('no_player');
    return { ok: true, card: publicCard(id, raw, now) };
  }

  // ---- gifts (paid by the game, see economy.sendGift)
  if (action === 'gift_send') {
    const to = String(args.uid ?? '');
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      const rawTo = to ? await tx.get(pathP(to)) : null;
      const friends = (await tx.get(`friends/${uid}`)) || {};
      const inbox = (to && (await tx.get(`gifts/${to}`))) || { inbox: [] };
      if (!raw || !rawTo) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      const q = economy.sanitizeProfile(rawTo, to, now);
      const related = Boolean((friends.list || {})[to]) || (p.club.id !== '' && p.club.id === q.club.id);
      if (!related) return fail('not_friends');
      const r = economy.sendGift(p, to, uid, now);
      if (!r.ok) return r;
      const list = (Array.isArray(inbox.inbox) ? inbox.inbox : []).filter((g) => now - toInt(g.at) < GIFT_KEEP_SEC);
      list.push({ from: uid, name: p.name, at: now });
      tx.set(`gifts/${to}`, { inbox: list.slice(-GIFT_INBOX_MAX) });
      saveP(tx, uid, p, raw);
      r.profile = p;
      r.uid = uid;
      return r;
    });
  }

  if (action === 'gifts') {
    const inbox = (await store.read(`gifts/${uid}`)) || { inbox: [] };
    const p = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    economy.refresh(p, uid, now);
    economy.giftCheck(p, '', uid, now);
    const list = (inbox.inbox || []).filter((g) => now - toInt(g.at) < GIFT_KEEP_SEC);
    return { ok: true, inbox: list, can_open: economy.GIFT_OPEN_CAP - p.gifts.opened, amount: economy.giftAmount(p.level), sent: p.gifts.sent, send_cap: economy.GIFT_SEND_CAP };
  }

  if (action === 'gift_open') {
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      const inbox = (await tx.get(`gifts/${uid}`)) || { inbox: [] };
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      const list = (inbox.inbox || []).filter((g) => now - toInt(g.at) < GIFT_KEEP_SEC);
      if (list.length === 0) return fail('no_gifts');
      const r = economy.openGifts(p, list.length, now);
      if (!r.ok) return r;
      tx.set(`gifts/${uid}`, { inbox: list.slice(r.opened) });
      saveP(tx, uid, p, raw);
      r.profile = p;
      r.uid = uid;
      return r;
    });
  }

  // ---- clubs: browse and leaderboard
  if (action === 'clubs_browse') {
    const q = typeof args.q === 'string' ? args.q.trim().toLowerCase().slice(0, 20) : '';
    const docs = q
      ? await store.query('clubs', { where: [['key', '>=', q], ['key', '<', q + '']], orderBy: ['key', 'asc'], limit: 20 })
      : await store.query('clubs', { orderBy: ['xp', 'desc'], limit: 30 });
    return { ok: true, clubs: docs.map((d) => clubPublic(d.id, d)) };
  }

  if (action === 'clubs_top') {
    const docs = await store.query('clubs', { orderBy: ['wins', 'desc'], limit: 50 });
    docs.sort((a, b) => toInt(b.wins) - toInt(a.wins) || toInt(b.xp) - toInt(a.xp));
    const me = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    return { ok: true, clubs: docs.map((d, i) => ({ place: i + 1, ...clubPublic(d.id, d), mine: d.id === me.club.id })) };
  }

  // ---- clubs: create, join, leave
  if (action === 'club_create') {
    const name = typeof args.name === 'string' ? args.name : '';
    const tag = typeof args.tag === 'string' ? args.tag.toUpperCase() : '';
    const err = checkClubName(name) || checkTag(tag) || checkText(args.desc ?? '', 120);
    if (err) return fail(err);
    const join = JOIN_MODES.includes(args.join) ? args.join : 'open';
    const cid = newCid(randInt);
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      const taken = await tx.get(`club_names/${name.toLowerCase()}`);
      const clash = await tx.get(`clubs/${cid}`);
      if (!raw) return fail('no_player');
      if (clash) return fail('server'); // 1 in 10^16: the app just tries again
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      if (taken) return fail('club_name_taken');
      if (p.club.id) return fail('in_club');
      if (p.level < economy.CLUB_CREATE_LEVEL) return fail('level_locked');
      if (p.coins < economy.CLUB_CREATE_COST) return fail('not_enough_coins');
      p.coins -= economy.CLUB_CREATE_COST;
      const c = {
        name, key: name.toLowerCase(), tag, desc: String(args.desc ?? '').trim(), join,
        emblem: clamp(toInt(args.emblem ?? 0), 0, EMBLEMS - 1), color: clamp(toInt(args.color ?? 0), 0, COLORS - 1),
        min_level: clamp(toInt(args.min_level ?? 1), 1, 60), owner: uid, created: now,
        members: { [uid]: { name: p.name, level: p.level, role: 'owner', joined: now } }, requests: {}, invites: {},
        xp: 0, rank: 0, wins: 0, losses: 0, settled: week - 1, last_result: null,
      };
      tx.set(`clubs/${cid}`, c);
      tx.set(`club_names/${c.key}`, { cid });
      p.club = { ...clubInfoFor(cid, c, p.club.best_rank), left_at: 0 };
      p.spinoff = { ...p.spinoff, club: cid, points: 0 };
      const r = { ok: true, levels: [], achievements: [], missions_done: [], extra: 0 };
      economy.grant(p, 'club_join', r);
      chatEvent(tx, cid, nowMs, uid, p.name, `${p.name} created the club`);
      saveP(tx, uid, p, raw);
      return { ...r, club_id: cid, profile: p, uid };
    });
  }

  if (action === 'club_join') {
    const cid = String(args.cid ?? '');
    if (!economy.isClubId(cid)) return fail('no_club');
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      const c = await tx.get(`clubs/${cid}`);
      const mine = await tx.get(`spinoffs/${week}_${cid}/members/${uid}`);
      const inv = await tx.get(`club_invites/${uid}`);
      if (!raw) return fail('no_player');
      if (!c) return fail('no_club');
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      if (p.club.id) return fail('in_club');
      if (now - p.club.left_at < economy.CLUB_REJOIN_SEC) return fail('rejoin_wait');
      if (p.level < Math.max(economy.CLUB_LEVEL, toInt(c.min_level))) return fail('level_locked');
      if (Object.keys(c.members).length >= economy.CLUB_MAX) return fail('club_full');
      const invited = Boolean((c.invites || {})[uid]);
      if (c.join === 'invite' && !invited) return fail('invite_only');
      if (c.join === 'request' && !invited) {
        c.requests = c.requests || {};
        if (Object.keys(c.requests).length >= 30) return fail('requests_full');
        c.requests[uid] = { name: p.name, level: p.level, at: now };
        tx.set(`clubs/${cid}`, c);
        return { ok: true, requested: true };
      }
      addMember(tx, cid, c, uid, p, raw, now, nowMs, mine);
      if (inv && inv.list) {
        delete inv.list[cid];
        tx.set(`club_invites/${uid}`, inv);
      }
      tx.set(`clubs/${cid}`, c);
      const r = { ok: true, levels: [], achievements: [], missions_done: [], extra: 0, joined: cid };
      economy.grant(p, 'club_join', r);
      saveP(tx, uid, p, raw);
      return { ...r, profile: p, uid };
    });
  }

  if (action === 'club_leave') {
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      const cid = p.club.id;
      if (!cid) return fail('not_in_club');
      const c = await tx.get(`clubs/${cid}`);
      if (c && c.members[uid]) {
        const role = c.members[uid].role;
        delete c.members[uid];
        const rest = Object.entries(c.members);
        if (rest.length === 0) {
          tx.del(`clubs/${cid}`);
          tx.del(`club_names/${c.key}`);
        } else {
          if (role === 'owner') {
            // the longest-serving officer (or member) takes over
            rest.sort((a, b) => (a[1].role === 'officer' ? 0 : 1) - (b[1].role === 'officer' ? 0 : 1) || a[1].joined - b[1].joined);
            c.members[rest[0][0]].role = 'owner';
            c.owner = rest[0][0];
            chatEvent(tx, cid, nowMs + 1, rest[0][0], rest[0][1].name, `${rest[0][1].name} now leads the club`);
          }
          tx.set(`clubs/${cid}`, c);
          chatEvent(tx, cid, nowMs, uid, p.name, `${p.name} left the club`);
        }
      }
      p.club = { ...economy.newClubInfo(), best_rank: p.club.best_rank, left_at: now };
      saveP(tx, uid, p, raw);
      return { ok: true, profile: p, uid };
    });
  }

  // ---- club view (settles last week, finds this week's opponent, syncs the player's rank)
  if (action === 'club_info') {
    const me = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    const cid = String(args.cid ?? '') || me.club.id;
    if (!economy.isClubId(cid)) return fail('no_club');
    const mineClub = cid === me.club.id;
    const c = mineClub ? await settle(store, cid, now) : await store.read(`clubs/${cid}`);
    if (!c) {
      if (mineClub) await dropDeadClub(store, uid, now);
      return fail('no_club');
    }
    const out = { ok: true, club: clubPublic(cid, c), last_result: c.last_result || null, ranks: economy.CLUB_RANKS };
    const pts = await sumPoints(store, week, cid);
    out.members = Object.entries(c.members).map(([id, m]) => ({ uid: id, name: m.name, level: m.level, role: m.role, joined: m.joined, points: (pts.members[id] || {}).points || 0 }))
      .sort((a, b) => b.points - a.points || a.joined - b.joined);
    if (!mineClub || !c.members[uid]) return out;
    const size = Object.keys(c.members).length;
    const pair = await ensurePair(store, week, cid, size, now);
    let opp = null;
    if (pair && pair.opp) {
      const oc = await store.read(`clubs/${pair.opp}`);
      opp = { name: oc ? oc.name : 'A rival club', tag: oc ? oc.tag : '', emblem: oc ? oc.emblem : 0, color: oc ? oc.color : 0, bot: false, points: (await sumPoints(store, week, pair.opp)).total };
    } else if (pair && pair.bot) {
      opp = { name: pair.bot.name, tag: pair.bot.tag, emblem: economy.stableHash(pair.bot.name) % EMBLEMS, color: economy.stableHash(pair.bot.tag) % COLORS, bot: true, points: botPoints(pair.bot, week, now) };
    }
    out.spinoff = { week, ends_at: economy.weekStartsAt(week + 1), us: pts.total, opp, searching: !pair, my_points: me.spinoff.points, my_today: me.spinoff.day === economy.dayOf(now) ? me.spinoff.day_points : 0, daily_cap: economy.SPINOFF_DAILY_CAP };
    out.my_role = c.members[uid].role;
    if (out.my_role !== 'member') out.requests = Object.entries(c.requests || {}).map(([id, r]) => ({ uid: id, name: r.name, level: r.level, at: r.at }));
    // Keep the player's copy of the club (rank sets their XP bonus) and their member entry current.
    const synced = await store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      const cc = await tx.get(`clubs/${cid}`);
      if (!raw || !cc || !cc.members[uid]) return null;
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      p.club = { ...p.club, ...clubInfoFor(cid, cc, p.club.best_rank) };
      cc.members[uid] = { ...cc.members[uid], name: p.name, level: p.level };
      tx.set(`clubs/${cid}`, cc);
      saveP(tx, uid, p, raw);
      return p;
    });
    if (synced) {
      out.profile = synced;
      out.uid = uid;
    }
    return out;
  }

  if (action === 'club_update') {
    return withMyClub(store, uid, now, async (tx, p, raw, cid, c, role) => {
      if (role !== 'owner') return fail('not_allowed');
      if (args.desc !== undefined) {
        const e = checkText(args.desc, 120);
        if (e) return fail(e);
        c.desc = String(args.desc).trim();
      }
      if (args.emblem !== undefined) c.emblem = clamp(toInt(args.emblem), 0, EMBLEMS - 1);
      if (args.color !== undefined) c.color = clamp(toInt(args.color), 0, COLORS - 1);
      if (args.join !== undefined && JOIN_MODES.includes(args.join)) c.join = args.join;
      if (args.min_level !== undefined) c.min_level = clamp(toInt(args.min_level), 1, 60);
      tx.set(`clubs/${cid}`, c);
      return { ok: true, club: clubPublic(cid, c) };
    });
  }

  // kick / promote / demote / transfer
  if (action === 'club_member') {
    const target = String(args.uid ?? '');
    const op = String(args.op ?? '');
    if (!['kick', 'promote', 'demote', 'transfer'].includes(op)) return fail('bad_op');
    return withMyClub(store, uid, now, async (tx, p, raw, cid, c, role) => {
      const t = c.members[target];
      if (!t || target === uid) return fail('not_member');
      if (!can(role, op, t.role)) return fail('not_allowed');
      const rawT = await tx.get(pathP(target));
      if (op === 'kick') {
        delete c.members[target];
        if (rawT) {
          const q = economy.sanitizeProfile(rawT, target, now);
          if (q.club.id === cid) {
            q.club = { ...economy.newClubInfo(), best_rank: q.club.best_rank, left_at: 0 };
            saveP(tx, target, q, rawT);
          }
        }
        chatEvent(tx, cid, nowMs, target, t.name, `${t.name} was removed from the club`);
      } else if (op === 'promote') {
        if (t.role !== 'member') return fail('not_allowed');
        t.role = 'officer';
        chatEvent(tx, cid, nowMs, target, t.name, `${t.name} is now an officer`);
      } else if (op === 'demote') {
        if (t.role !== 'officer') return fail('not_allowed');
        t.role = 'member';
      } else {
        t.role = 'owner';
        c.members[uid].role = 'officer';
        c.owner = target;
        chatEvent(tx, cid, nowMs, target, t.name, `${t.name} now leads the club`);
      }
      tx.set(`clubs/${cid}`, c);
      return { ok: true };
    });
  }

  if (action === 'club_request') {
    const target = String(args.uid ?? '');
    return withMyClub(store, uid, now, async (tx, p, raw, cid, c, role) => {
      if (!can(role, 'accept', 'member')) return fail('not_allowed');
      const req = (c.requests || {})[target];
      if (!req) return fail('no_request');
      delete c.requests[target];
      if (args.accept === true) {
        const rawT = await tx.get(pathP(target));
        const mine = await tx.get(`spinoffs/${week}_${cid}/members/${target}`);
        if (!rawT) return fail('no_player');
        const q = economy.sanitizeProfile(rawT, target, now);
        economy.refresh(q, target, now);
        if (q.club.id) {
          tx.set(`clubs/${cid}`, c);
          return fail('in_club');
        }
        if (Object.keys(c.members).length >= economy.CLUB_MAX) return fail('club_full');
        if (q.level < economy.CLUB_LEVEL) {
          tx.set(`clubs/${cid}`, c);
          return fail('level_locked');
        }
        addMember(tx, cid, c, target, q, rawT, now, nowMs, mine);
        economy.grant(q, 'club_join', { achievements: [], extra: 0 });
        saveP(tx, target, q, rawT);
      }
      tx.set(`clubs/${cid}`, c);
      return { ok: true };
    });
  }

  if (action === 'club_invite') {
    if (typeof args.name !== 'string') return fail('no_player');
    const holder = await store.read(`names/${economy.nameKey(args.name.trim())}`);
    if (!holder) return fail('no_player');
    const target = holder.uid;
    return withMyClub(store, uid, now, async (tx, p, raw, cid, c, role) => {
      if (!can(role, 'invite', 'member')) return fail('not_allowed');
      if (c.members[target]) return fail('already_member');
      const inv = (await tx.get(`club_invites/${target}`)) || { list: {} };
      c.invites = c.invites || {};
      if (Object.keys(c.invites).length >= 40) return fail('invites_full');
      c.invites[target] = now;
      inv.list = inv.list || {};
      inv.list[cid] = { name: c.name, tag: c.tag, emblem: c.emblem, color: c.color, from: p.name, at: now };
      tx.set(`clubs/${cid}`, c);
      tx.set(`club_invites/${target}`, inv);
      return { ok: true };
    });
  }

  if (action === 'my_invites') {
    const inv = (await store.read(`club_invites/${uid}`)) || { list: {} };
    return { ok: true, invites: Object.entries(inv.list || {}).map(([cid, v]) => ({ cid, ...v })) };
  }

  // ---- chat
  if (action === 'club_chat') {
    const me = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    if (!me.club.id) return fail('not_in_club');
    const docs = await store.query(`clubs/${me.club.id}/chat`, { orderBy: ['at', 'desc'], limit: CHAT_SHOWN });
    return { ok: true, messages: docs.reverse().map((d) => ({ id: d.id, at: d.at, uid: d.uid, name: d.name, kind: d.kind, text: d.text, ev: d.ev || '', ev_id: d.ev_id || '' })) };
  }

  if (action === 'club_chat_send') {
    const err = checkText(args.text, CHAT_MAX);
    if (err) return fail(err);
    const text = String(args.text).trim();
    if (!text) return fail('text');
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      if (!raw) return fail('no_player');
      if (nowMs - toInt(raw._c) < CHAT_GAP_MS) return fail('too_fast');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (!p.club.id) return fail('not_in_club');
      const c = await tx.get(`clubs/${p.club.id}`);
      if (!c || !c.members[uid]) return fail('not_in_club');
      tx.set(`clubs/${p.club.id}/chat/${nowMs}_${uid.slice(0, 8)}`, { at: nowMs, uid, name: p.name, kind: 'msg', text });
      tx.set(pathP(uid), { ...raw, _c: nowMs });
      return { ok: true };
    });
  }

  if (action === 'club_report') {
    const id = String(args.id ?? '').slice(0, 80);
    const me = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    if (!me.club.id || !/^[0-9A-Za-z_-]+$/.test(id)) return fail('no_message');
    const msg = await store.read(`clubs/${me.club.id}/chat/${id}`);
    if (!msg) return fail('no_message');
    await store.transact(async (tx) => {
      tx.set(`reports/${id}_${uid.slice(0, 8)}`, { club: me.club.id, msg: id, text: msg.text, author: msg.uid, reporter: uid, at: now });
    });
    return { ok: true };
  }

  // ---- club treasury: a member chips in their own coins; at the goal the whole club gets a week
  // of bonus XP. Coins only ever leave the player, so nothing of value passes between players.
  if (action === 'club_chip_in') {
    return withMyClub(store, uid, now, async (tx, p, raw, cid, c) => {
      economy.refresh(p, uid, now);
      const boosting = toInt(c.boost_until ?? 0) > now;
      if (boosting) return fail('boost_active');
      const r = economy.clubChipIn(p);
      if (!r.ok) return r;
      c.treasury = toInt(c.treasury ?? 0) + r.amount;
      if (c.treasury >= economy.CLUB_BOOST_GOAL) {
        c.treasury = 0;
        c.boost_until = now + economy.CLUB_BOOST_SEC;
        chatEvent(tx, cid, nowMs + 1, 'club', c.name, `Treasury full! Everyone gets +${economy.CLUB_BOOST_XP}% XP for a week`);
      }
      p.club = { ...p.club, ...clubInfoFor(cid, c, p.club.best_rank) };
      chatEvent(tx, cid, nowMs, uid, p.name, `${p.name} chipped in ${r.amount} coins`);
      tx.set(`clubs/${cid}`, c);
      saveP(tx, uid, p, raw);
      r.club = clubPublic(cid, c);
      r.profile = p;
      r.uid = uid;
      return r;
    });
  }

  // ---- spinoff rewards
  if (action === 'claim_spinoff') {
    const before = economy.sanitizeProfile(await store.read(pathP(uid)), uid, now);
    economy.refresh(before, uid, now);
    const ls = before.last_spinoff;
    let outcome = { won: false };
    if (!ls.claimed && ls.club) {
      const c = await settle(store, ls.club, now);
      if (c && c.last_result && toInt(c.last_result.week) === ls.week) outcome = { won: Boolean(c.last_result.won), us: c.last_result.us, them: c.last_result.them, opp: c.last_result.opp };
    }
    return store.transact(async (tx) => {
      const raw = await tx.get(pathP(uid));
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      economy.refresh(p, uid, now);
      const r = economy.claimSpinoff(p, outcome);
      if (r.ok) saveP(tx, uid, p, raw);
      r.outcome = outcome;
      r.profile = p;
      r.uid = uid;
      return r;
    });
  }

  return fail('unknown_action');
}

// Both players become friends (and the Better Together badge is earned).
// When a player deletes their account: leave their club (handing it on if they led it), drop
// them from every friend list, and delete their friends, gifts and club invites.
async function forgetPlayer(store, uid, nowMs, randInt) {
  await processClubs({ store, uid, action: 'club_leave', args: {}, nowMs, randInt });
  const f = (await store.read(`friends/${uid}`)) || {};
  const others = new Set([...Object.keys(f.list || {}), ...Object.keys(f.incoming || {}), ...Object.keys(f.outgoing || {})]);
  for (const id of others) {
    await store.transact(async (tx) => {
      const theirs = await tx.get(`friends/${id}`);
      if (!theirs) return;
      for (const k of ['list', 'incoming', 'outgoing']) if (theirs[k]) delete theirs[k][uid];
      tx.set(`friends/${id}`, theirs);
    });
  }
  await store.transact(async (tx) => {
    tx.del(`friends/${uid}`);
    tx.del(`gifts/${uid}`);
    tx.del(`club_invites/${uid}`);
  });
}

function befriend(tx, uid, to, mine, theirs, raw, rawTo, now) {
  delete mine.incoming[to];
  delete mine.outgoing[to];
  delete theirs.incoming[uid];
  delete theirs.outgoing[uid];
  mine.list[to] = { at: now };
  theirs.list[uid] = { at: now };
  tx.set(`friends/${uid}`, mine);
  tx.set(`friends/${to}`, theirs);
  const p = economy.sanitizeProfile(raw, uid, now);
  const q = economy.sanitizeProfile(rawTo, to, now);
  const r = { ok: true, friends: true, levels: [], achievements: [], missions_done: [], extra: 0 };
  economy.grant(p, 'friend1', r);
  economy.grant(q, 'friend1', { achievements: [], extra: 0 });
  saveP(tx, uid, p, raw);
  saveP(tx, to, q, rawTo);
  r.profile = p;
  r.uid = uid;
  return r;
}

// Adds a member: the club entry, the player's copy of the club, and any Spinoff points they had
// already earned for this club this week (so leaving and coming back never loses them).
function addMember(tx, cid, c, uid, p, raw, now, nowMs, mineDoc) {
  c.members[uid] = { name: p.name, level: p.level, role: 'member', joined: now };
  if (c.requests) delete c.requests[uid];
  if (c.invites) delete c.invites[uid];
  p.club = { ...clubInfoFor(cid, c, p.club.best_rank), left_at: 0 };
  p.spinoff = { ...p.spinoff, club: cid, points: mineDoc ? Math.max(0, toInt(mineDoc.points)) : 0 };
  chatEvent(tx, cid, nowMs, uid, p.name, `${p.name} joined the club`);
}

// Runs fn(tx, profile, raw, cid, club, myRole) for the player's own club.
function withMyClub(store, uid, now, fn) {
  return store.transact(async (tx) => {
    const raw = await tx.get(pathP(uid));
    if (!raw) return fail('no_player');
    const p = economy.sanitizeProfile(raw, uid, now);
    if (!p.club.id) return fail('not_in_club');
    const c = await tx.get(`clubs/${p.club.id}`);
    if (!c || !c.members[uid]) return fail('not_in_club');
    return fn(tx, p, raw, p.club.id, c, c.members[uid].role);
  });
}

// The player's club was deleted (or they were removed): clear their copy.
async function dropDeadClub(store, uid, now) {
  await store.transact(async (tx) => {
    const raw = await tx.get(pathP(uid));
    if (!raw) return;
    const p = economy.sanitizeProfile(raw, uid, now);
    p.club = { ...economy.newClubInfo(), best_rank: p.club.best_rank, left_at: 0 };
    saveP(tx, uid, p, raw);
  });
}

// Called from the spin transaction: the member's Spinoff total, and chat posts for big moments.
function afterSpin(tx, uid, p, r, nowMs) {
  if (!r.ok || !p.club.id) return;
  if (r.club_points > 0) tx.set(`spinoffs/${p.spinoff.week}_${p.club.id}/members/${uid}`, { name: p.name, points: p.spinoff.points });
  const posts = [];
  for (const lv of r.levels) posts.push(`${p.name} reached level ${lv}`);
  // ev/id let the app show the badge's name; text is the fallback.
  const evs = posts.map((text) => ({ text }));
  for (const a of r.achievements) evs.push({ text: `${p.name} earned a badge`, ev: 'ach', ev_id: a });
  const bet = toInt(r.bet);
  if (r.spin && bet > 0 && r.spin.total_win >= bet * BIG_WIN_X) evs.push({ text: `${p.name} won ${r.spin.total_win} coins (${Math.floor(r.spin.total_win / bet)}x)!`, ev: 'win', ev_id: String(r.spin.total_win) });
  evs.slice(0, 3).forEach((e, i) => tx.set(`clubs/${p.club.id}/chat/${nowMs}_${uid.slice(0, 8)}_${i}`, { at: nowMs + i, uid, name: p.name, kind: 'event', ...e }));
}

module.exports = {
  processClubs, afterSpin, forgetPlayer, CLUB_ACTIONS, checkClubName, checkTag, checkText, can, botOpponent, botPoints, blocked,
  EMBLEMS, COLORS, JOIN_MODES, PAIR_WAIT_SEC, BOT_PER_MEMBER, CHAT_MAX,
};
