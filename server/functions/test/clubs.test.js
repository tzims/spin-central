'use strict';
// Friends, gifts, clubs, chat and the Club Spinoff, run against the in-memory store.

const test = require('node:test');
const assert = require('node:assert/strict');
const { processAction, memoryStore } = require('../src/handler');
const economy = require('../src/economy');
const clubs = require('../src/clubs');

const T = Date.UTC(2026, 11, 8, 12, 0, 0); // a Tuesday
const randInt = (n) => require('node:crypto').randomInt(n);

function world() {
  const store = memoryStore();
  let clock = T;
  const call = async (uid, action, args = {}, advance = 1000) => {
    clock += advance;
    return (await processAction({ store, uid, action, args, nowMs: clock, randInt })).body;
  };
  const player = async (uid, name, level = 10, coins = 2000000) => {
    await call(uid, 'profile');
    const p = store.docs.get(`players/${uid}`);
    p.level = level;
    p.coins = coins;
    await call(uid, 'set_name', { name });
  };
  return { store, call, player, at: () => clock, jump: (ms) => { clock += ms; } };
}

test('friends: request, accept, badge, remove', async () => {
  const w = world();
  await w.player('u1', 'Alpha');
  await w.player('u2', 'Bravo');
  assert.equal((await w.call('u1', 'friend_request', { name: 'nobody' })).error, 'no_player');
  assert.equal((await w.call('u1', 'friend_request', { name: 'alpha' })).error, 'own_name');
  assert.equal((await w.call('u1', 'friend_request', { name: 'BRAVO' })).sent, true);
  let f2 = await w.call('u2', 'friends');
  assert.equal(f2.incoming.length, 1);
  assert.equal(f2.incoming[0].name, 'Alpha');
  const acc = await w.call('u2', 'friend_respond', { uid: 'u1', accept: true });
  assert.equal(acc.friends, true);
  assert.ok(acc.profile.achievements.includes('friend1'));
  const f1 = await w.call('u1', 'friends');
  assert.equal(f1.friends.length, 1);
  assert.equal(f1.friends[0].uid, 'u2');
  assert.equal((await w.call('u1', 'friend_request', { name: 'Bravo' })).error, 'already_friends');
  await w.call('u1', 'friend_remove', { uid: 'u2' });
  f2 = await w.call('u2', 'friends');
  assert.equal(f2.friends.length, 0);
});

test('gifts are paid by the game: the sender keeps their coins; limits apply', async () => {
  const w = world();
  await w.player('a', 'Giver', 9);
  await w.player('b', 'Taker', 9, 1000);
  assert.equal((await w.call('a', 'gift_send', { uid: 'b' })).error, 'not_friends');
  await w.call('a', 'friend_request', { name: 'Taker' });
  await w.call('b', 'friend_respond', { uid: 'a', accept: true });
  const before = w.store.docs.get('players/a').coins;
  const sent = await w.call('a', 'gift_send', { uid: 'b' });
  assert.equal(sent.ok, true);
  assert.equal(sent.profile.coins, before, 'sending a gift costs nothing');
  assert.equal((await w.call('a', 'gift_send', { uid: 'b' })).error, 'already_sent');
  const box = await w.call('b', 'gifts');
  assert.equal(box.inbox.length, 1);
  const opened = await w.call('b', 'gift_open');
  const gift = economy.giftAmount(opened.profile.level);
  assert.equal(opened.reward, gift);
  assert.equal(opened.profile.coins, 1000 + 3000 + gift, 'start + Better Together badge + the gift');
  assert.equal((await w.call('b', 'gift_open')).error, 'no_gifts');
});

test('clubs: create, join, roles, chat filter, kick, size limit', async () => {
  const w = world();
  await w.player('own', 'Owner1');
  await w.player('low', 'Lowbie', 3, 999999);
  assert.equal((await w.call('low', 'club_create', { name: 'Low Club', tag: 'LOW' })).error, 'level_locked');
  await w.player('nine', 'Ninelvl', economy.CLUB_LEVEL - 1);
  assert.equal((await w.call('own', 'club_create', { name: 'Bad Shit', tag: 'BAD' })).error, 'club_name_blocked');
  assert.equal((await w.call('own', 'club_create', { name: 'Neon Crew', tag: 'neon!' })).error, 'club_tag');
  const made = await w.call('own', 'club_create', { name: 'Neon Crew', tag: 'NEON', desc: 'Friendly spinners', join: 'open', emblem: 3, color: 2 });
  assert.equal(made.ok, true);
  assert.equal(made.profile.coins, 2000000 - economy.CLUB_CREATE_COST + 3000, 'creating costs coins; joining earns the Team Player badge');
  assert.ok(made.profile.achievements.includes('club_join'));
  const cid = made.club_id;
  await w.player('m1', 'Member1');
  await w.player('m2', 'Member2');
  assert.equal((await w.call('nine', 'club_join', { cid })).error, 'level_locked', 'clubs open at level 5');
  assert.equal((await w.call('m1', 'club_join', { cid })).joined, cid);
  assert.equal((await w.call('m2', 'club_join', { cid })).joined, cid);
  assert.equal((await w.call('m1', 'club_member', { uid: 'm2', op: 'kick' })).error, 'not_allowed');
  assert.equal((await w.call('own', 'club_member', { uid: 'm1', op: 'promote' })).ok, true);
  assert.equal((await w.call('m1', 'club_member', { uid: 'm2', op: 'kick' })).ok, true, 'officers can remove members');
  assert.equal(w.store.docs.get('players/m2').club.id, '', 'the removed player no longer has the club');
  assert.equal((await w.call('m1', 'club_member', { uid: 'own', op: 'kick' })).error, 'not_allowed');
  assert.equal((await w.call('m1', 'club_chat_send', { text: 'you are a twat' })).error, 'text_blocked');
  assert.equal((await w.call('m1', 'club_chat_send', { text: 'Good luck this week!' })).ok, true);
  assert.equal((await w.call('m1', 'club_chat_send', { text: 'again' }, 100)).error, 'too_fast');
  const chat = await w.call('own', 'club_chat');
  assert.ok(chat.messages.some((m) => m.kind === 'msg' && m.text === 'Good luck this week!'));
  assert.ok(chat.messages.some((m) => m.kind === 'event' && m.text.includes('joined')));
  assert.equal((await w.call('own', 'club_report', { id: chat.messages.find((m) => m.kind === 'msg').id })).ok, true);
  for (let i = 0; i < 25; i++) {
    await w.player(`x${i}`, `Extra${i}`);
    const r = await w.call(`x${i}`, 'club_join', { cid });
    if (i < economy.CLUB_MAX - 2) assert.equal(r.joined, cid, `extra ${i}`);
    else assert.equal(r.error, 'club_full');
  }
  // The owner leaving hands the club to the officer.
  await w.call('own', 'club_leave');
  assert.equal(w.store.docs.get(`clubs/${cid}`).members.m1.role, 'owner');
});

test('request-only clubs and invites', async () => {
  const w = world();
  await w.player('o', 'Boss');
  const cid = (await w.call('o', 'club_create', { name: 'Quiet Ones', tag: 'QT', join: 'request' })).club_id;
  await w.player('r', 'Asker');
  assert.equal((await w.call('r', 'club_join', { cid })).requested, true);
  const info = await w.call('o', 'club_info');
  assert.equal(info.requests.length, 1);
  assert.equal((await w.call('o', 'club_request', { uid: 'r', accept: true })).ok, true);
  assert.equal(w.store.docs.get('players/r').club.id, cid);
  await w.call('o', 'club_update', { join: 'invite' });
  await w.player('i', 'Invitee');
  assert.equal((await w.call('i', 'club_join', { cid })).error, 'invite_only');
  assert.equal((await w.call('o', 'club_invite', { name: 'Invitee' })).ok, true);
  assert.equal((await w.call('i', 'my_invites')).invites[0].cid, cid);
  assert.equal((await w.call('i', 'club_join', { cid })).joined, cid);
});

test('Club Spinoff: points come from playing (capped), clubs pair up, results settle and pay', async () => {
  const w = world();
  await w.player('a', 'AceOne');
  await w.player('b', 'BeeTwo');
  const ca = (await w.call('a', 'club_create', { name: 'Club Alpha', tag: 'ALP' })).club_id;
  const cb = (await w.call('b', 'club_create', { name: 'Club Bravo', tag: 'BRV' })).club_id;
  let ia = await w.call('a', 'club_info');
  assert.equal(ia.spinoff.searching, true);
  const ib = await w.call('b', 'club_info');
  assert.equal(ib.spinoff.opp.name, 'Club Alpha', 'the waiting club is paired with the next one');
  ia = await w.call('a', 'club_info');
  assert.equal(ia.spinoff.opp.name, 'Club Bravo');
  // A plays more spins at a higher bet tier than B; wins don't matter.
  for (let i = 0; i < 12; i++) assert.equal((await w.call('a', 'spin', { machine: 'volt_grid', bet_index: 2 })).club_points, 3);
  for (let i = 0; i < 5; i++) await w.call('b', 'spin', { machine: 'volt_grid', bet_index: 0 });
  ia = await w.call('a', 'club_info');
  assert.equal(ia.spinoff.us, 36);
  assert.equal(ia.spinoff.opp.points, 5);
  // Daily cap.
  const pa = w.store.docs.get('players/a');
  pa.spinoff.day_points = economy.SPINOFF_DAILY_CAP - 1;
  pa.spinoff.points = economy.SPINOFF_MIN_POINTS + 49; // A plays enough to share the rewards; B doesn't
  assert.equal((await w.call('a', 'spin', { machine: 'volt_grid', bet_index: 2 })).club_points, 1);
  assert.equal((await w.call('a', 'spin', { machine: 'volt_grid', bet_index: 2 })).club_points, 0);
  // Next week: both clubs settle; A won.
  w.jump(7 * 86400 * 1000);
  ia = await w.call('a', 'club_info');
  assert.equal(ia.last_result.won, true);
  assert.equal(ia.club.wins, 1);
  assert.equal(ia.club.xp, economy.CLUB_XP_WIN);
  assert.equal(ia.club.rank, 1);
  assert.equal(ia.profile.club.rank, 1, 'members pick up the new rank (XP bonus)');
  const claimA = await w.call('a', 'claim_spinoff');
  assert.equal(claimA.won, true);
  assert.equal(claimA.reward, economy.SPINOFF_WIN.bets * economy.betUnit(10));
  assert.equal((await w.call('a', 'claim_spinoff')).error, 'nothing_to_claim');
  const claimB = await w.call('b', 'claim_spinoff');
  assert.equal(claimB.won, false);
  assert.equal(claimB.too_few, true, 'under 150 points: no share');
  assert.equal(claimB.reward, 0);
  // Club treasury: chipping in costs the player; a full treasury gives the club a week of bonus XP.
  const chip = await w.call('a', 'club_chip_in');
  assert.equal(chip.ok, true);
  assert.equal(chip.amount, economy.chipInAmount(10));
  w.store.docs.get(`clubs/${ca}`).chips = economy.CLUB_BOOST_GOAL - 1;
  const full = await w.call('a', 'club_chip_in');
  assert.ok(full.profile.club.boost_until > 0, 'boost starts');
  assert.equal((await w.call('a', 'club_chip_in')).error, 'boost_active');
  const boosted = await w.call('a', 'spin', { machine: 'volt_grid', bet_index: 2 });
  assert.equal(boosted.ok, true);
  assert.equal(w.store.docs.get(`clubs/${cb}`).losses, 1);
  assert.ok(ca && cb);
});

test('a club with no opponent plays a computer club sized to it', async () => {
  const w = world();
  await w.player('s', 'Solo');
  await w.call('s', 'club_create', { name: 'Lonely Hearts', tag: 'LH' });
  assert.equal((await w.call('s', 'club_info')).spinoff.searching, true);
  w.jump((clubs.PAIR_WAIT_SEC + 60) * 1000);
  const info = await w.call('s', 'club_info');
  assert.equal(info.spinoff.opp.bot, true);
  const bot = clubs.botOpponent(economy.weekOf(Math.floor(w.at() / 1000)), info.club.id, 1);
  assert.ok(bot.final >= clubs.BOT_PER_MEMBER * 0.8 && bot.final <= clubs.BOT_PER_MEMBER * 1.2);
});

test('deleting an account leaves the club and every friend list', async () => {
  const w = world();
  await w.player('gone', 'Leaver');
  await w.player('pal', 'Pal');
  await w.call('gone', 'friend_request', { name: 'Pal' });
  await w.call('pal', 'friend_respond', { uid: 'gone', accept: true });
  const cid = (await w.call('gone', 'club_create', { name: 'Short Lived', tag: 'SL' })).club_id;
  await w.call('pal', 'club_join', { cid });
  await w.call('pal', 'gift_send', { uid: 'gone' });
  assert.equal((await w.call('gone', 'delete_account')).ok, true);
  assert.equal(w.store.docs.get('players/gone'), undefined);
  assert.equal(w.store.docs.get('friends/gone'), undefined);
  assert.equal(w.store.docs.get('gifts/gone'), undefined);
  assert.equal((await w.call('pal', 'friends')).friends.length, 0);
  const c = w.store.docs.get(`clubs/${cid}`);
  assert.equal(c.members.gone, undefined);
  assert.equal(c.members.pal.role, 'owner', 'the club passes to the remaining member');
});

test('club rules', () => {
  assert.equal(clubs.checkClubName('Ok Name 1'), '');
  assert.equal(clubs.checkClubName(' x'), 'club_name_length');
  assert.equal(clubs.checkClubName('Two  spaces'), 'club_name_chars');
  assert.equal(clubs.checkClubName('N4z1 club'), 'club_name_blocked');
  assert.equal(clubs.checkTag('AB1'), '');
  assert.equal(clubs.checkTag('a'), 'club_tag');
  assert.equal(clubs.checkText('sh1t', 140), 'text_blocked');
  assert.equal(clubs.can('owner', 'kick', 'officer'), true);
  assert.equal(clubs.can('officer', 'kick', 'officer'), false);
  assert.equal(clubs.can('member', 'invite', 'member'), false);
});

test('word filter: ordinary names pass, rude words and staff names do not', () => {
  for (const n of ['Smash It', 'Grape Escape', 'Spicy Spins', 'Peacock Club', 'Swanky Slots', 'Spin Staffers', 'Badminton Crew']) {
    assert.equal(economy.hasBlocked(n, true), false, n);
  }
  for (const n of ['Fuck Club', 'Big Dick Spins', 'Admin Team', 'SpinCentral Crew', 'Sh1t Club', 'Official Spins']) {
    assert.equal(economy.hasBlocked(n, true), true, n);
  }
  assert.equal(economy.hasBlocked('thanks for the support team', false), false);
});
