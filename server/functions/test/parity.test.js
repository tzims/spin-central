'use strict';
// Checks the server rules give exactly the same results as the game's GDScript rules.
// Regenerate vectors.json with: godot --headless --path SpinCentral --script res://tests/make_vectors.gd

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const volt = require('../src/volt');
const economy = require('../src/economy');

const vectors = JSON.parse(fs.readFileSync(path.join(__dirname, 'vectors.json'), 'utf8'));
// Round-trip through JSON so both sides are compared in the same form.
const norm = (x) => JSON.parse(JSON.stringify(x));
const noRandom = () => { throw new Error('random number used in a forced-grid test'); };

test('Volt Grid spins match the game', () => {
  assert.ok(vectors.volt.length > 100);
  for (const [i, v] of vectors.volt.entries()) {
    const out = volt.spin(v.input.bet, volt.sanitizeState(v.input.state), noRandom, v.input.grid);
    assert.deepEqual(norm(out), norm(v.output), `volt case ${i}`);
  }
});

test('economy scenarios match the game step by step', () => {
  for (const sc of vectors.economy) {
    let p = economy.sanitizeProfile(null, sc.uid, sc.start);
    for (const [i, step] of sc.steps.entries()) {
      let res;
      if (step.action === 'set_coins') {
        p.coins = step.args.coins;
        res = { ok: true };
      } else if (step.action === 'ad') {
        res = economy.grantAdReward(p, step.now);
      } else if (step.action === 'buy') {
        res = economy.grantPurchase(p, step.args.product_id);
      } else {
        res = economy.handle(step.action, p, step.args, sc.uid, step.now, noRandom, true);
      }
      const where = `${sc.uid} step ${i} (${step.action})`;
      assert.deepEqual(norm(res), norm(step.result), `${where}: result`);
      assert.deepEqual(norm(p), norm(step.profile), `${where}: profile`);
      // The server re-reads the profile from Firestore every call: sanitising must not change it.
      p = economy.sanitizeProfile(norm(p), sc.uid, step.now);
      assert.deepEqual(norm(p), norm(step.profile), `${where}: profile survives a save/load`);
    }
  }
});

test('helpers match the game', () => {
  vectors.xp.forEach((xp, i) => assert.equal(economy.xpNeeded(i + 1), xp, `xp level ${i + 1}`));
  for (const [uid, name] of Object.entries(vectors.names)) assert.equal(economy.guestName(uid), name);
  for (const m of vectors.missions) assert.deepEqual(economy.rollMissions(m.uid, m.day), m.list);
});
