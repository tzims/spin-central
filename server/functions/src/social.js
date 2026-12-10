'use strict';
// Phone link, offers opt-in and friend referrals.
//
// Rules:
// - A phone number can be linked to one player. We keep a keyed hash of it (phones/{hash}) so the
//   same number can never claim friend bonuses twice, even after an account is deleted.
// - The number itself is kept in contacts/{uid} (needed to send offers if the player opts in);
//   it is deleted with the account. Offers are off unless the player ticks the box.
// - Referral codes need a linked phone. Both players get REFERRAL_BONUS coins. A code brings in at
//   most REFERRAL_CAP friends; a player can use one code, within REFERRAL_WINDOW_DAYS of joining.

const crypto = require('node:crypto');
const economy = require('./economy');
const { toInt } = require('./volt');

const MAX_SENDS_PER_DAY = 5;
const MAX_CHECKS = 6;
const MARKETING_WORDING = 'Text me occasional Spin Central offers. I can stop any time by replying STOP or in Settings.';
const SOCIAL_ACTIONS = new Set(['phone_start', 'phone_verify', 'set_marketing', 'referral_info', 'redeem_referral']);

// Accepts UK numbers written locally (07700 900123) or any number in international form (+44..., 0044...).
function normalisePhone(raw) {
  if (typeof raw !== 'string' || raw.length > 32) return null;
  let s = raw.replace(/[\s\-().]/g, '');
  if (s.startsWith('00')) s = '+' + s.slice(2);
  else if (s.startsWith('0')) s = '+44' + s.slice(1);
  if (!/^\+[1-9]\d{7,14}$/.test(s)) return null;
  return s;
}

const phoneHash = (e164, secret) => crypto.createHmac('sha256', secret).update(e164).digest('hex');

function newCode(randInt) {
  let c = '';
  for (let i = 0; i < economy.REF_CODE_LEN; i++) c += economy.REF_CODE_CHARS[randInt(economy.REF_CODE_CHARS.length)];
  return c;
}

const fail = (error) => ({ ok: false, error });

async function processSocial({ store, uid, action, args, nowMs, randInt, sms, phoneSecret }) {
  const now = Math.floor(nowMs / 1000);
  const day = economy.dayOf(now);
  const playerPath = `players/${uid}`;

  if (action === 'phone_start') {
    if (!sms) return fail('sms_unavailable');
    const phone = normalisePhone(args.phone);
    if (!phone) return fail('bad_phone');
    const hash = phoneHash(phone, phoneSecret);
    const gate = await store.transact(async (tx) => {
      const raw = await tx.get(playerPath);
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (p.social.phone_verified) return fail('already_verified');
      const owner = await tx.get(`phones/${hash}`);
      if (owner && owner.uid !== uid && (await tx.get(`players/${owner.uid}`))) return fail('phone_in_use');
      const pend = (await tx.get(`phone_pending/${uid}`)) || {};
      const sends = pend.day === day ? toInt(pend.sends) : 0;
      if (sends >= MAX_SENDS_PER_DAY) return fail('too_many_codes');
      tx.set(`phone_pending/${uid}`, { hash, day, sends: sends + 1, checks: 0, at: now });
      return { ok: true };
    });
    if (!gate.ok) return gate;
    try {
      await sms.start(phone);
    } catch {
      return fail('sms_failed');
    }
    return { ok: true, sent: true };
  }

  if (action === 'phone_verify') {
    if (!sms) return fail('sms_unavailable');
    const phone = normalisePhone(args.phone);
    const code = typeof args.code === 'string' ? args.code.trim() : '';
    if (!phone) return fail('bad_phone');
    if (!/^\d{4,8}$/.test(code)) return fail('bad_code');
    const hash = phoneHash(phone, phoneSecret);
    // Count the attempt first, so guessing is limited even if the provider check is slow.
    const gate = await store.transact(async (tx) => {
      const pend = await tx.get(`phone_pending/${uid}`);
      if (!pend || pend.hash !== hash) return fail('no_code_sent');
      if (toInt(pend.checks) >= MAX_CHECKS) return fail('too_many_tries');
      tx.set(`phone_pending/${uid}`, { ...pend, checks: toInt(pend.checks) + 1 });
      return { ok: true };
    });
    if (!gate.ok) return gate;
    let approved = false;
    try {
      approved = await sms.check(phone, code);
    } catch {
      return fail('sms_failed');
    }
    if (!approved) return fail('wrong_code');
    return store.transact(async (tx) => {
      const raw = await tx.get(playerPath);
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (p.social.phone_verified) return fail('already_verified');
      const owner = await tx.get(`phones/${hash}`);
      if (owner && owner.uid !== uid && (await tx.get(`players/${owner.uid}`))) return fail('phone_in_use');
      const marketing = args.marketing === true;
      // A number used before keeps its history, so bonuses can't be claimed again with it.
      tx.set(`phones/${hash}`, { uid, redeemed: Boolean(owner && owner.redeemed), invites: owner ? toInt(owner.invites) : 0, at: now });
      tx.set(`contacts/${uid}`, { phone, marketing, marketing_at: marketing ? now : 0, wording: marketing ? MARKETING_WORDING : '', verified_at: now });
      p.social.phone_verified = true;
      p.social.phone_hash = hash;
      p.social.marketing = marketing;
      tx.set(playerPath, { ...p, _t: raw._t || 0, _d: raw._d || 0 });
      return { ok: true, profile: p, uid };
    });
  }

  if (action === 'set_marketing') {
    return store.transact(async (tx) => {
      const raw = await tx.get(playerPath);
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (!p.social.phone_verified) return fail('phone_required');
      const contact = (await tx.get(`contacts/${uid}`)) || {};
      const on = args.opt_in === true;
      tx.set(`contacts/${uid}`, { ...contact, marketing: on, marketing_at: now, wording: on ? MARKETING_WORDING : '' });
      p.social.marketing = on;
      tx.set(playerPath, { ...p, _t: raw._t || 0, _d: raw._d || 0 });
      return { ok: true, profile: p, uid };
    });
  }

  if (action === 'referral_info') {
    return store.transact(async (tx) => {
      const raw = await tx.get(playerPath);
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (!p.social.phone_verified) return fail('phone_required');
      if (!p.social.ref_code) {
        for (let i = 0; i < 8 && !p.social.ref_code; i++) {
          const c = newCode(randInt);
          if (!(await tx.get(`ref_codes/${c}`))) p.social.ref_code = c;
        }
        if (!p.social.ref_code) return fail('server');
        tx.set(`ref_codes/${p.social.ref_code}`, { uid, at: now });
        tx.set(playerPath, { ...p, _t: raw._t || 0, _d: raw._d || 0 });
      }
      return { ok: true, profile: p, uid, ...referralStatus(p, now) };
    });
  }

  if (action === 'redeem_referral') {
    const code = typeof args.code === 'string' ? args.code.trim().toUpperCase() : '';
    if (!economy.isRefCode(code)) return fail('bad_code');
    return store.transact(async (tx) => {
      const raw = await tx.get(playerPath);
      if (!raw) return fail('no_player');
      const p = economy.sanitizeProfile(raw, uid, now);
      if (!p.social.phone_verified) return fail('phone_required');
      if (p.social.referred) return fail('already_redeemed');
      if (now - p.created > economy.REFERRAL_WINDOW_DAYS * economy.DAY_SEC) return fail('too_late');
      const ref = await tx.get(`ref_codes/${code}`);
      if (!ref) return fail('bad_code');
      if (ref.uid === uid) return fail('own_code');
      const refRaw = await tx.get(`players/${ref.uid}`);
      if (!refRaw) return fail('bad_code');
      const r = economy.sanitizeProfile(refRaw, ref.uid, now);
      const myPhone = await tx.get(`phones/${p.social.phone_hash}`);
      const refPhone = await tx.get(`phones/${r.social.phone_hash}`);
      if (!myPhone || !refPhone) return fail('phone_required');
      if (myPhone.redeemed) return fail('already_redeemed');
      if (toInt(refPhone.invites) >= economy.REFERRAL_CAP || r.social.invites >= economy.REFERRAL_CAP) return fail('referrer_full');

      p.coins += economy.REFERRAL_BONUS;
      p.social.referred = true;
      r.coins += economy.REFERRAL_BONUS;
      r.social.invites += 1;
      r.social.ref_coins += economy.REFERRAL_BONUS;
      tx.set(`phones/${p.social.phone_hash}`, { ...myPhone, redeemed: true });
      tx.set(`phones/${r.social.phone_hash}`, { ...refPhone, invites: toInt(refPhone.invites) + 1 });
      tx.set(playerPath, { ...p, _t: raw._t || 0, _d: raw._d || 0 });
      tx.set(`players/${ref.uid}`, { ...r, _t: refRaw._t || 0, _d: refRaw._d || 0 });
      tx.set(`referrals/${uid}`, { referrer: ref.uid, code, bonus: economy.REFERRAL_BONUS, at: now });
      return { ok: true, reward: economy.REFERRAL_BONUS, profile: p, uid };
    });
  }

  return fail('unknown_action');
}

function referralStatus(p, now) {
  return {
    code: p.social.ref_code,
    invites: p.social.invites,
    cap: economy.REFERRAL_CAP,
    bonus: economy.REFERRAL_BONUS,
    can_redeem: p.social.phone_verified && !p.social.referred && now - p.created <= economy.REFERRAL_WINDOW_DAYS * economy.DAY_SEC,
  };
}

module.exports = { processSocial, normalisePhone, phoneHash, SOCIAL_ACTIONS, MARKETING_WORDING };
