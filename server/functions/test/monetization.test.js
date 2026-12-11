'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { processAction, processAdReward, memoryStore } = require('../src/handler');
const { verifySsv } = require('../src/admob_ssv');
const { accountToken } = require('../src/apple');
const economy = require('../src/economy');

const T = 1765238400000;
const rand = (n) => crypto.randomInt(n);

// ---------------------------------------------------------------- AdMob SSV

const { publicKey, privateKey } = crypto.generateKeyPairSync('ec', { namedCurve: 'P-256' });
const KEYS = { 3335741209: publicKey.export({ type: 'spki', format: 'pem' }) };

function signedQuery(fields, key = privateKey) {
  const msg = new URLSearchParams(fields).toString();
  const sig = crypto.sign('sha256', Buffer.from(msg), key).toString('base64url');
  return `${msg}&signature=${sig}&key_id=3335741209`;
}
const adFields = (uid, tx, ts = T) => ({ ad_network: '5450213213286189855', ad_unit: '1234', reward_amount: '1', reward_item: 'coins', timestamp: String(ts), transaction_id: tx, user_id: uid });

test('ad callbacks: genuine ones verify, forged or altered ones do not', () => {
  const q = signedQuery(adFields('player1', 'tx123'));
  assert.deepEqual(verifySsv(q, KEYS, T + 5000), { ok: true, uid: 'player1', transactionId: 'tx123', timestampMs: T });
  assert.equal(verifySsv(q.replace('player1', 'player2'), KEYS, T).error, 'bad_signature');
  const forger = crypto.generateKeyPairSync('ec', { namedCurve: 'P-256' }).privateKey;
  assert.equal(verifySsv(signedQuery(adFields('player1', 'tx9'), forger), KEYS, T).error, 'bad_signature');
  assert.equal(verifySsv(q, KEYS, T + 3 * 3600 * 1000).error, 'stale');
  assert.equal(verifySsv('user_id=x', KEYS, T).error, 'no_signature');
  assert.equal(verifySsv(q.replace('key_id=3335741209', 'key_id=1'), KEYS, T).error, 'unknown_key');
});

test('ad rewards: paid once per ad, capped per day', async () => {
  const store = memoryStore();
  await processAction({ store, uid: 'p1', action: 'profile', args: {}, nowMs: T, randInt: rand });
  const grant = (tx, nowMs = T) => processAdReward({ store, uid: 'p1', transactionId: tx, nowMs });
  assert.equal((await grant('a1')).reward, economy.adReward(1));
  assert.equal((await grant('a1')).duplicate, true);
  for (let i = 2; i <= economy.AD_DAILY_CAP; i++) assert.equal((await grant('a' + i)).ok, true);
  assert.equal((await grant('a99')).error, 'ad_limit');
  const coins = store.docs.get('players/p1').coins;
  assert.equal(coins, economy.STARTING_COINS + economy.adReward(1) * economy.AD_DAILY_CAP);
  assert.equal((await grant('b1', T + 86400000)).ok, true);
  assert.equal((await processAdReward({ store, uid: 'ghost', transactionId: 'g1', nowMs: T })).error, 'no_player');
});

// ---------------------------------------------------------------- purchases

const fakeApple = (map) => async (jws) => {
  if (!map[jws]) throw new Error('invalid');
  return { transactionId: '', productId: '', type: 'Consumable', environment: 'Sandbox', revoked: false, appAccountToken: '', ...map[jws] };
};

test('purchases: verified once, refused when fake, refunded, wrong product or another player', async () => {
  const store = memoryStore();
  const verifyPurchase = fakeApple({
    good: { transactionId: '2000001', productId: 'sc.coins.140k', appAccountToken: accountToken('p1') },
    sub: { transactionId: '2000002', productId: 'sc.coins.140k', type: 'Auto-Renewable Subscription' },
    refunded: { transactionId: '2000003', productId: 'sc.coins.40k', revoked: true },
    other: { transactionId: '2000004', productId: 'sc.coins.40k', appAccountToken: accountToken('someone-else') },
    unknown: { transactionId: '2000005', productId: 'sc.coins.999m' },
    notoken: { transactionId: '2000006', productId: 'sc.coins.40k' },
  });
  const buy = (uid, jws) => processAction({ store, uid, action: 'purchase', args: { jws: jws.padEnd(12, '.') }, nowMs: T, randInt: rand, verifyPurchase: (j) => verifyPurchase(j.replace(/\.+$/, '')), accountToken });

  let r = await buy('p1', 'good');
  assert.equal(r.status, 200);
  assert.equal(r.body.reward, 140000);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS + 140000);
  r = await buy('p1', 'good');
  assert.equal(r.body.duplicate, true);
  assert.equal(r.body.profile.coins, economy.STARTING_COINS + 140000);
  assert.equal((await buy('p2', 'good')).body.error, 'wrong_account');
  assert.equal((await buy('p1', 'notoken')).body.ok, true);
  assert.equal((await buy('p2', 'notoken')).body.error, 'already_used');
  assert.equal((await buy('p1', 'forged')).body.error, 'bad_receipt');
  assert.equal((await buy('p1', 'sub')).body.error, 'unknown_product');
  assert.equal((await buy('p1', 'unknown')).body.error, 'unknown_product');
  assert.equal((await buy('p1', 'refunded')).body.error, 'refunded');
  assert.equal((await buy('p1', 'other')).body.error, 'wrong_account');
  assert.equal(store.docs.get('players/p1').purchases.count, 2);
  assert.equal(store.docs.get('players/p1').coins, economy.STARTING_COINS + 140000 + 40000);
});

test('account token is a stable UUID', () => {
  const t = accountToken('abc');
  assert.match(t, /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-a[0-9a-f]{3}-[0-9a-f]{12}$/);
  assert.equal(t, accountToken('abc'));
  assert.notEqual(t, accountToken('abd'));
});
