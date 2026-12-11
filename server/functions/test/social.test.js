'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { processAction, memoryStore } = require('../src/handler');
const { normalisePhone } = require('../src/social');
const { fakeSms } = require('../src/sms');
const economy = require('../src/economy');

const rand = (n) => crypto.randomInt(n);
const T = 1765238400000;
const DAY = 86400000;

function setup() {
  const store = memoryStore();
  const sms = fakeSms();
  const call = (uid, action, args = {}, nowMs = T) => processAction({ store, uid, action, args, nowMs, randInt: rand, sms, phoneSecret: 's3cret' }).then((r) => r.body);
  const link = async (uid, phone, nowMs = T, marketing = false) => {
    assert.equal((await call(uid, 'phone_start', { phone }, nowMs)).ok, true);
    return call(uid, 'phone_verify', { phone, code: '123456', marketing }, nowMs);
  };
  return { store, sms, call, link };
}

test('phone numbers are normalised (UK local or international)', () => {
  assert.equal(normalisePhone('07700 900123'), '+447700900123');
  assert.equal(normalisePhone('+44 7700-900123'), '+447700900123');
  assert.equal(normalisePhone('0044 7700 900123'), '+447700900123');
  assert.equal(normalisePhone('+1 (415) 555-0100'), '+14155550100');
  assert.equal(normalisePhone('123'), null);
  assert.equal(normalisePhone('hello'), null);
  assert.equal(normalisePhone(42), null);
});

test('phone link: code checked, one number per player, number not in the profile', async () => {
  const { store, call, link } = setup();
  await call('a', 'profile');
  await call('b', 'profile');
  assert.equal((await call('a', 'phone_verify', { phone: '07700900123', code: '123456' })).error, 'no_code_sent');
  await call('a', 'phone_start', { phone: '07700900123' });
  assert.equal((await call('a', 'phone_verify', { phone: '07700900123', code: '000000' })).error, 'wrong_code');
  const ok = await call('a', 'phone_verify', { phone: '07700900123', code: '123456', marketing: true });
  assert.equal(ok.ok, true);
  assert.equal(ok.profile.social.phone_verified, true);
  assert.equal(ok.profile.social.marketing, true);
  assert.ok(!JSON.stringify(ok.profile).includes('7700900123'), 'raw number never sent back in the profile');
  assert.equal(store.docs.get('contacts/a').phone, '+447700900123');
  assert.match(store.docs.get('contacts/a').wording, /STOP/);
  assert.equal((await call('a', 'phone_start', { phone: '07700900999' })).error, 'already_verified');
  assert.equal((await call('b', 'phone_start', { phone: '+447700900123' })).error, 'phone_in_use');
  const b = await link('b', '07700900456');
  assert.equal(b.ok, true);
  assert.equal(b.profile.social.marketing, false, 'offers are off unless ticked');
  assert.equal((await call('b', 'set_marketing', { opt_in: true })).profile.social.marketing, true);
  assert.equal((await call('b', 'set_marketing', { opt_in: false })).profile.social.marketing, false);
  assert.equal(store.docs.get('contacts/b').marketing, false);
});

test('guessing codes and sending texts are limited', async () => {
  const { call } = setup();
  await call('a', 'profile');
  for (let i = 0; i < 5; i++) assert.equal((await call('a', 'phone_start', { phone: '07700900123' })).ok, true);
  assert.equal((await call('a', 'phone_start', { phone: '07700900123' })).error, 'too_many_codes');
  for (let i = 0; i < 6; i++) assert.equal((await call('a', 'phone_verify', { phone: '07700900123', code: '111111' })).error, 'wrong_code');
  assert.equal((await call('a', 'phone_verify', { phone: '07700900123', code: '123456' })).error, 'too_many_tries');
  assert.equal((await call('a', 'phone_start', { phone: '07700900123' }, T + DAY)).ok, true, 'new day, new codes');
  assert.equal((await call('a', 'phone_verify', { phone: '07700900123', code: '123456' }, T + DAY)).ok, true);
});

test('referral: both get 50,000 once; codes need a phone; abuse is refused', async () => {
  const { store, call, link } = setup();
  await call('ref', 'profile');
  await call('new', 'profile');
  assert.equal((await call('ref', 'referral_info')).error, 'phone_required');
  await link('ref', '07700900001');
  const info = await call('ref', 'referral_info');
  assert.equal(info.ok, true);
  assert.match(info.code, /^[A-Z2-9]{6}$/);
  assert.equal((await call('ref', 'referral_info')).code, info.code, 'code stays the same');

  assert.equal((await call('new', 'redeem_referral', { code: info.code })).error, 'phone_required');
  await link('new', '07700900002');
  assert.equal((await call('new', 'redeem_referral', { code: 'ZZZZZZ' })).error, 'bad_code');
  assert.equal((await call('ref', 'redeem_referral', { code: info.code })).error, 'own_code');
  const before = store.docs.get('players/ref').coins;
  const r = await call('new', 'redeem_referral', { code: info.code.toLowerCase() });
  assert.equal(r.ok, true);
  assert.equal(r.reward, 50000);
  assert.equal(r.profile.coins, economy.STARTING_COINS + 50000);
  assert.equal(store.docs.get('players/ref').coins, before + 50000);
  assert.equal(store.docs.get('players/ref').social.invites, 1);
  assert.equal((await call('new', 'redeem_referral', { code: info.code })).error, 'already_redeemed');

  // Delete and come back with the same phone: the number keeps its history, so no second bonus.
  await call('new', 'delete_account');
  assert.equal(store.docs.has('contacts/new'), false);
  await call('new2', 'profile');
  assert.equal((await link('new2', '07700900002')).ok, true, 'number can move to a new account');
  assert.equal((await call('new2', 'redeem_referral', { code: info.code })).error, 'already_redeemed');

  // Too late: more than 7 days after joining.
  await call('old', 'profile', {}, T);
  await link('old', '07700900003', T + 8 * DAY);
  assert.equal((await call('old', 'redeem_referral', { code: info.code }, T + 8 * DAY)).error, 'too_late');
});

test('referral cap: a code brings in at most 10 friends', async () => {
  const { call, link } = setup();
  await call('ref', 'profile');
  await link('ref', '07700900100');
  const { code } = await call('ref', 'referral_info');
  for (let i = 0; i < 11; i++) {
    const uid = `f${i}`;
    await call(uid, 'profile');
    await link(uid, `077009002${String(i).padStart(2, '0')}`);
    const r = await call(uid, 'redeem_referral', { code });
    if (i < 10) assert.equal(r.ok, true, `friend ${i}`);
    else assert.equal(r.error, 'referrer_full');
  }
});

test('phone linking reports unavailable when no text provider is set up', async () => {
  const store = memoryStore();
  await processAction({ store, uid: 'a', action: 'profile', args: {}, nowMs: T, randInt: rand });
  const r = await processAction({ store, uid: 'a', action: 'phone_start', args: { phone: '07700900123' }, nowMs: T, randInt: rand });
  assert.equal(r.body.error, 'sms_unavailable');
});
