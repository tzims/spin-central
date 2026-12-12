'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { processAction, memoryStore } = require('../src/handler');
const economy = require('../src/economy');

const rand = (n) => crypto.randomInt(n);
const T = 1765238400000; // Tuesday 9 Dec 2025 00:00 UTC

test('full flow: profile, daily, join a board, spin for points, rate limit, delete', async () => {
  const store = memoryStore();
  const call = (action, args, nowMs) => processAction({ store, uid: 'u1', action, args, nowMs, randInt: rand });

  let r = await call('profile', {}, T);
  assert.equal(r.status, 200);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS);
  assert.equal(r.body.profile.missions.list.length, 3);
  assert.ok(store.docs.has('players/u1'));
  assert.equal(store.docs.get(`activity/${economy.dayOf(T / 1000)}`).players, 1);

  r = await call('claim_daily', {}, T + 1000);
  assert.equal(r.body.ok, true);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS + economy.DAILY_BETS[0] * economy.betUnit(1));
  assert.equal((await call('claim_daily', {}, T + 2000)).body.error, 'already_claimed');
  assert.equal(store.docs.get(`activity/${economy.dayOf(T / 1000)}`).players, 1); // counted once a day

  // Spins before joining earn no points.
  let t = T + 10000;
  r = await call('spin', { machine: 'volt_grid', bet_index: 1 }, t);
  assert.equal(r.body.points, 0);
  r = await call('join_board', { machine: 'volt_grid' }, t + 500);
  assert.equal(r.body.ok, true);
  const week = r.body.profile.weekly.week;
  assert.equal(store.docs.get(`boards/${week}_volt_grid/scores/u1`).points, 0);
  for (let i = 0; i < 10; i++) {
    t += 1200;
    const s = await call('spin', { machine: 'volt_grid', bet_index: 1 }, t);
    assert.equal(s.body.ok, true);
    assert.equal(s.body.points, 20); // second bet tier: 20 points a spin
  }
  assert.equal(store.docs.get(`boards/${week}_volt_grid/scores/u1`).points, 200);
  const prof = (await call('profile', {}, t + 5000)).body.profile;
  assert.equal(prof.machines.volt_grid.spins, 11);
  assert.equal(prof.weekly.boards.volt_grid, 200);

  const a = await call('spin', { machine: 'volt_grid', bet_index: 0 }, t + 10000);
  const b = await call('spin', { machine: 'volt_grid', bet_index: 0 }, t + 10100);
  assert.equal(a.body.ok, true);
  assert.equal(b.body.error, 'too_fast');
  assert.equal((await call('spin', { machine: 'volt_grid', bet_index: 5 }, t + 20000)).body.error, 'bet_locked');

  assert.equal((await call('hack', {}, t)).status, 404);
  assert.equal((await call('delete_account', {}, t)).body.ok, true);
  assert.equal(store.docs.has('players/u1'), false);
});

test('leaderboard: players and rivals ranked together, ties share a rank, rivals go at 1,000 players', async () => {
  const store = memoryStore();
  const now = Math.floor(T / 1000);
  const week = economy.weekOf(now);
  const put = (uid, points, at) => store.docs.set(`boards/${week}_volt_grid/scores/${uid}`, { name: `P${uid}`, points, level: 3, at });
  put('a', 50000, 1); put('b', 120000, 2); put('c', 50000, 3); put('d', 9, 4);
  const p = economy.newProfile('c', now);
  p.weekly.boards.volt_grid = 50000;
  store.docs.set('players/c', p);

  const r = await processAction({ store, uid: 'c', action: 'leaderboard', args: { machine: 'volt_grid' }, nowMs: T, randInt: rand });
  assert.equal(r.status, 200);
  assert.equal(r.body.ok, true);
  assert.deepEqual(r.body.top.slice(0, 3).map((x) => [x.name, x.rank]), [['Pb', 1], ['Pa', 2], ['Pc', 2]]);
  assert.equal(r.body.top.find((x) => x.me).name, 'Pc');
  assert.equal(r.body.me.rank, 2);
  assert.equal(r.body.me.tier, 1); // #2 to #5
  assert.equal(r.body.total, 4 + economy.RIVALS_MAX); // no activity recorded yet: a full set of rivals
  assert.equal(r.body.top.filter((x) => x.rival).length, economy.RIVALS_MAX);
  assert.ok(r.body.ends_at > now && r.body.ends_at - now <= 7 * 86400);
  assert.equal(new Date(r.body.ends_at * 1000).getUTCDay(), 1); // resets on Monday (00:00 UK = 00:00 UTC in winter)

  // Once the game has 1,000 players a day, the next week has no rivals.
  const nextWeekNow = economy.weekStartsAt(week + 1) + 3600;
  store.docs.set(`activity/${economy.dayOf(economy.weekStartsAt(week + 1)) - 1}`, { players: 1000 });
  const next = await processAction({ store, uid: 'c', action: 'leaderboard', args: { machine: 'volt_grid' }, nowMs: nextWeekNow * 1000, randInt: rand });
  assert.equal(next.body.top.length, 0);
  assert.equal(next.body.me.joined, false);

  const nobody = await processAction({ store, uid: 'zz', action: 'leaderboard', args: { machine: 'volt_grid' }, nowMs: T, randInt: rand });
  assert.equal(nobody.body.me.rank, 0);
  assert.equal(store.docs.has('players/zz'), false); // viewing never creates a player
  const bad = await processAction({ store, uid: 'c', action: 'leaderboard', args: { machine: 'nope' }, nowMs: T, randInt: rand });
  assert.equal(bad.body.error, 'unknown_machine');
});

test('only two boards a week', () => {
  economy.PLAYABLE.push('test_b');
  economy.MACHINE_LEVEL.test_b = 1;
  try {
    const p = economy.newProfile('x', 0);
    assert.equal(economy.joinBoard(p, 'magma_vaults').error, 'machine_locked'); // opens at level 5
    p.level = 5;
    assert.equal(economy.joinBoard(p, 'volt_grid').ok, true);
    assert.equal(economy.joinBoard(p, 'magma_vaults').ok, true);
    assert.equal(economy.joinBoard(p, 'volt_grid').ok, true); // already in: fine
    assert.equal(economy.joinBoard(p, 'test_b').error, 'board_limit');
    assert.equal(economy.joinBoard(p, 'nope').error, 'unknown_machine');
  } finally {
    economy.PLAYABLE.splice(economy.PLAYABLE.indexOf('test_b'), 1);
    delete economy.MACHINE_LEVEL.test_b;
  }
});

test('last week: rewards paid once, by final rank among players and rivals', async () => {
  const store = memoryStore();
  const t0 = T / 1000;
  const week = economy.weekOf(t0);
  const call = (uid, action, args, sec) => processAction({ store, uid, action, args, nowMs: sec * 1000, randInt: rand });
  await call('top', 'join_board', { machine: 'volt_grid' }, t0);
  await call('low', 'join_board', { machine: 'volt_grid' }, t0);
  // Give "top" a score above every rival and "low" a single spin's worth.
  const top = store.docs.get('players/top');
  top.weekly.boards.volt_grid = 999999;
  store.docs.set('players/top', top);
  store.docs.set(`boards/${week}_volt_grid/scores/top`, { name: 'Top', points: 999999, level: 5, at: 1 });
  const low = store.docs.get('players/low');
  low.weekly.boards.volt_grid = 10;
  store.docs.set('players/low', low);
  store.docs.set(`boards/${week}_volt_grid/scores/low`, { name: 'Low', points: 10, level: 1, at: 2 });

  assert.equal((await call('top', 'claim_week', {}, t0 + 60)).body.error, 'nothing_to_claim'); // week not over

  const after = economy.weekStartsAt(week + 1) + 100;
  const r = await call('top', 'claim_week', {}, after);
  assert.equal(r.body.ok, true);
  assert.equal(r.body.rewards[0].rank, 1);
  assert.equal(r.body.reward, economy.BOARD_REWARDS[0].coins);
  assert.equal(r.body.xp, 10000);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS + economy.BOARD_REWARDS[0].coins + (r.body.level_coins || 0), 'board reward plus level-up coins from its XP');
  assert.ok(r.body.levels.length > 0);
  assert.equal((await call('top', 'claim_week', {}, after + 10)).body.error, 'nothing_to_claim');

  const l = await call('low', 'claim_week', {}, after);
  assert.equal(l.body.ok, true);
  assert.equal(l.body.rewards[0].tier, 5); // bottom half: the entry reward
  assert.equal(l.body.reward, economy.BOARD_REWARDS[5].coins);
});

test('usernames: checked, unique ignoring capitals, change once a week', async () => {
  const store = memoryStore();
  const t0 = T / 1000;
  const call = (uid, name, sec) => processAction({ store, uid, action: 'set_name', args: { name }, nowMs: sec * 1000, randInt: rand });
  assert.equal((await call('a', 'Volt_Queen', t0)).body.ok, true);
  assert.equal(store.docs.get('names/volt_queen').uid, 'a');
  assert.equal((await call('b', 'volt_QUEEN', t0)).body.error, 'name_taken');
  assert.equal((await call('b', 'ab', t0)).body.error, 'name_length');
  assert.equal((await call('b', 'Bad Name', t0)).body.error, 'name_chars');
  assert.equal((await call('b', '9lives', t0)).body.error, 'name_chars');
  assert.equal((await call('b', 'Sh1tHead', t0)).body.error, 'name_blocked');
  assert.equal((await call('b', 'Spin_Admin', t0)).body.error, 'name_blocked');
  assert.equal((await call('a', 'NewName', t0 + 60)).body.error, 'name_cooldown');
  const r = await call('a', 'NewName', t0 + 8 * 86400);
  assert.equal(r.body.ok, true);
  assert.equal(r.body.profile.name, 'NewName');
  assert.equal(store.docs.has('names/volt_queen'), false); // the old name is free again
  assert.equal((await call('b', 'Volt_Queen', t0 + 8 * 86400)).body.ok, true);
});

test('weeks start Monday 00:00 London time, summer and winter', () => {
  const summer = economy.weekStartsAt(economy.weekOf(Date.UTC(2026, 6, 15) / 1000)); // July
  assert.equal(new Date(summer * 1000).toISOString(), '2026-07-12T23:00:00.000Z'); // Sunday 23:00 UTC = Monday 00:00 BST
  const winter = economy.weekStartsAt(economy.weekOf(Date.UTC(2026, 0, 15) / 1000));
  assert.equal(new Date(winter * 1000).toISOString(), '2026-01-12T00:00:00.000Z');
  // Sunday 23:30 UTC in summer is already Monday in the UK: a new week.
  assert.equal(economy.weekOf(Date.UTC(2026, 6, 12, 23, 30) / 1000), economy.weekOf(Date.UTC(2026, 6, 13, 12) / 1000));
  assert.notEqual(economy.weekOf(Date.UTC(2026, 6, 12, 22, 30) / 1000), economy.weekOf(Date.UTC(2026, 6, 12, 23, 30) / 1000));
  // Clocks change on the last Sundays of March and October.
  assert.equal(economy.ukOffset(Date.UTC(2026, 2, 29, 0, 59) / 1000), 0);
  assert.equal(economy.ukOffset(Date.UTC(2026, 2, 29, 1, 0) / 1000), 3600);
  assert.equal(economy.ukOffset(Date.UTC(2026, 9, 25, 0, 59) / 1000), 3600);
  assert.equal(economy.ukOffset(Date.UTC(2026, 9, 25, 1, 0) / 1000), 0);
});

test('rivals: fewer as players grow, scores climb through the week to their final', () => {
  assert.equal(economy.rivalCount(0), 30);
  assert.equal(economy.rivalCount(500), 15);
  assert.equal(economy.rivalCount(1000), 0);
  assert.equal(economy.rivalCount(5000), 0);
  const week = economy.weekOf(T / 1000);
  const rs = economy.rivals(week, 'volt_grid', 30);
  assert.equal(rs.length, 30);
  assert.deepEqual(rs, economy.rivals(week, 'volt_grid', 30)); // same every time
  assert.notDeepEqual(rs.map((r) => r.name), economy.rivals(week + 1, 'volt_grid', 30).map((r) => r.name));
  const start = economy.weekStartsAt(week);
  const r = rs[0];
  assert.equal(economy.rivalPoints(r, week, start), 0);
  let last = 0;
  for (let h = 0; h <= 7 * 24; h += 6) {
    const v = economy.rivalPoints(r, week, start + h * 3600);
    assert.ok(v >= last);
    last = v;
  }
  assert.equal(economy.rivalPoints(r, week, economy.weekStartsAt(week + 1)), r.final);
  assert.ok(r.final <= 26000 * 1.15 && r.final >= 26000 * 0.85); // a dedicated player can beat the best rival
});

test('gifts: three a day, no XP; profile pictures must be unlocked', () => {
  const p = economy.newProfile('g1', T / 1000);
  const now = T / 1000;
  for (const to of ['fa', 'fb', 'fc']) assert.equal(economy.sendGift(p, to, 'g1', now).ok, true);
  assert.equal(p.xp, 0);
  assert.equal(economy.sendGift(p, 'fd', 'g1', now).error, 'gift_limit');
  assert.equal(p.banner.pic, 'initial');
  assert.equal(economy.setBanner(p, 'night', [], '', '', 'ruby').ok, true);
  assert.equal(economy.setBanner(p, 'night', [], '', '', 'rocket').error, 'pic_locked');
  assert.equal(economy.setBanner(p, 'night', []).ok, true);
  assert.equal(p.banner.pic, 'ruby');
});

test('starter mission: level 5, paid once', async () => {
  const store = memoryStore();
  const call = (action, args, nowMs) => processAction({ store, uid: 'u9', action, args, nowMs, randInt: rand });
  await call('profile', {}, T);
  assert.equal((await call('claim_starter_mission', {}, T + 1000)).body.error, 'not_ready');
  const doc = store.docs.get('players/u9');
  doc.level = economy.STARTER_MISSION_LEVEL;
  const r = await call('claim_starter_mission', {}, T + 2000);
  assert.equal(r.body.ok, true);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS + economy.STARTER_MISSION_COINS);
  assert.equal(r.body.profile.tokens.magma_vaults, economy.STARTER_MISSION_TOKENS);
  assert.equal((await call('claim_starter_mission', {}, T + 3000)).body.error, 'already_claimed');
});
