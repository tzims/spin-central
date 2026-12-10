'use strict';
// Checks the server rules give exactly the same results as the game's GDScript rules.
// Regenerate vectors.json with: godot --headless --path SpinCentral --script res://tests/make_vectors.gd

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const volt = require('../src/volt');
const magma = require('../src/magma');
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

test('Magma Vaults spins match the game, features included', () => {
  assert.ok(vectors.magma.length > 400);
  let locks = 0;
  let wheels = 0;
  let golds = 0;
  for (const [i, v] of vectors.magma.entries()) {
    const out = magma.spin(v.bet, v.seed);
    assert.deepEqual(norm(out), norm(v.output), `magma case ${i} (seed ${v.seed})`);
    if (out.triggered) locks += 1;
    if (Object.keys(out.wheel).length > 0) wheels += 1;
    if (out.triggered && out.lock.gold) golds += 1;
  }
  assert.ok(locks >= 150 && wheels >= 150 && golds >= 25);
});

test('economy scenarios match the game step by step', () => {
  for (const sc of vectors.economy) {
    let p = economy.sanitizeProfile(null, sc.uid, sc.start);
    for (const [i, step] of sc.steps.entries()) {
      let res;
      if (step.action === 'set_coins') {
        p.coins = step.args.coins;
        res = { ok: true };
      } else if (step.action === 'set_level') {
        p.level = step.args.level;
        res = { ok: true };
      } else if (step.action === 'ad') {
        res = economy.grantAdReward(p, step.now);
      } else if (step.action === 'buy') {
        res = economy.grantPurchase(p, step.args.product_id);
      } else if (step.action === 'set_name') {
        economy.refresh(p, sc.uid, step.now);
        res = economy.setName(p, step.args.name, step.now);
      } else if (step.action === 'claim_week') {
        economy.refresh(p, sc.uid, step.now);
        res = economy.claimWeek(p, step.args.places);
      } else if (step.action === 'set_club') {
        economy.refresh(p, sc.uid, step.now);
        const cd = step.args.club;
        const info = { ...economy.newClubInfo(), best_rank: p.club.best_rank };
        if (cd.id) Object.assign(info, { id: cd.id, name: cd.name, tag: cd.tag, rank: cd.rank, best_rank: Math.max(info.best_rank, cd.rank) });
        p.club = info;
        res = { ok: true };
      } else if (step.action === 'gift_send') {
        economy.refresh(p, sc.uid, step.now);
        res = economy.sendGift(p, step.args.to, sc.uid, step.now);
      } else if (step.action === 'gift_open') {
        economy.refresh(p, sc.uid, step.now);
        res = economy.openGifts(p, step.args.count, step.now);
      } else if (step.action === 'claim_spinoff') {
        economy.refresh(p, sc.uid, step.now);
        res = economy.claimSpinoff(p, { won: step.args.won });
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

test('UK weeks, rivals, reward tiers, names and bet unlocks match the game', () => {
  assert.ok(vectors.uk.length > 300);
  for (const u of vectors.uk) {
    assert.equal(economy.ukOffset(u.t), u.offset, `offset at ${u.t}`);
    assert.equal(economy.weekOf(u.t), u.week, `week at ${u.t}`);
    assert.equal(economy.weekStartsAt(u.week), u.start, `start of week ${u.week}`);
  }
  for (const r of vectors.rivals) {
    if (r.players !== undefined) {
      assert.equal(economy.rivalCount(r.players), r.count);
      continue;
    }
    const list = economy.rivals(r.week, r.machine, r.count);
    assert.deepEqual(norm(list), norm(r.list));
    const pts = [];
    for (const x of list) for (const h of [0, 13, 50, 99, 150, 167, 170]) pts.push(economy.rivalPoints(x, r.week, economy.weekStartsAt(r.week) + h * 3600 + 1234));
    assert.deepEqual(pts, r.points);
  }
  for (const [rank, total, tier] of vectors.tiers) assert.equal(economy.rewardTier(rank, total), tier, `tier ${rank}/${total}`);
  for (const [name, err] of Object.entries(vectors.check_name)) assert.equal(economy.checkName(name), err, name);
  for (const [spins, lv] of vectors.mastery) assert.equal(economy.masteryLevel(spins), lv);
  for (const [lv, ms, idx] of vectors.bet_index) assert.equal(economy.unlockedBetIndex(lv, ms), idx);
});
