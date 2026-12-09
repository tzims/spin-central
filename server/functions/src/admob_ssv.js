'use strict';
// AdMob rewarded-ad server-side verification (SSV).
// When a player finishes a rewarded ad, Google (not the phone) calls our "admobReward" URL with
// signed query parameters. We check Google's signature, so a modified app can't fake ad rewards.
// Docs: https://developers.google.com/admob/android/ssv (same callback format for iOS)

const crypto = require('node:crypto');

const KEYS_URL = 'https://www.gstatic.com/admob/reward/verifier-keys.json';
const KEY_CACHE_MS = 24 * 3600 * 1000;
const MAX_AGE_MS = 60 * 60 * 1000; // ignore callbacks older than an hour
let cache = { at: 0, keys: null };

async function fetchKeys(fetchFn = fetch) {
  if (cache.keys && Date.now() - cache.at < KEY_CACHE_MS) return cache.keys;
  const res = await fetchFn(KEYS_URL);
  if (!res.ok) throw new Error(`admob keys ${res.status}`);
  const body = await res.json();
  const keys = {};
  for (const k of body.keys || []) keys[String(k.keyId)] = k.pem;
  cache = { at: Date.now(), keys };
  return keys;
}

/**
 * Checks a callback. rawQuery is the URL query string exactly as received (without "?").
 * keys maps key id -> PEM public key. Returns { ok, error?, uid, transactionId, timestampMs }.
 */
function verifySsv(rawQuery, keys, nowMs) {
  const sigAt = rawQuery.indexOf('&signature=');
  if (sigAt < 0) return { ok: false, error: 'no_signature' };
  const message = rawQuery.slice(0, sigAt);
  const params = new URLSearchParams(rawQuery);
  const signature = params.get('signature');
  const keyId = params.get('key_id');
  const pem = keys[String(keyId)];
  if (!signature || !pem) return { ok: false, error: 'unknown_key' };
  let valid = false;
  try {
    valid = crypto.verify('sha256', Buffer.from(message, 'utf8'), pem, Buffer.from(signature, 'base64url'));
  } catch {
    valid = false;
  }
  if (!valid) return { ok: false, error: 'bad_signature' };
  const uid = params.get('user_id') || '';
  const transactionId = params.get('transaction_id') || '';
  const timestampMs = Number(params.get('timestamp') || 0);
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(uid)) return { ok: false, error: 'bad_user' };
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(transactionId)) return { ok: false, error: 'bad_transaction' };
  if (!(timestampMs > 0) || Math.abs(nowMs - timestampMs) > MAX_AGE_MS) return { ok: false, error: 'stale' };
  return { ok: true, uid, transactionId, timestampMs };
}

module.exports = { fetchKeys, verifySsv, KEYS_URL };
