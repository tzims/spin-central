'use strict';
// Local stand-in for Firebase, for testing the game's online code before a real project exists.
// Mimics: Auth sign-up (guest), token refresh, and the "api" function, with an in-memory store.
//   node tools/fake_server.js            (listens on http://127.0.0.1:8787)
// Then put SpinCentral/config/firebase.json pointing at it (see the setup guide). Never used in production.

const http = require('node:http');
const crypto = require('node:crypto');
const { processAction, processAdReward, memoryStore } = require('../src/handler');
const { accountToken } = require('../src/apple');
const { fakeSms } = require('../src/sms');

const sms = fakeSms(); // every text-message code is 123456

// Test receipts look like "mock:<product id>:<transaction id>". The real server only accepts Apple-signed ones.
async function mockVerify(jws) {
  const m = /^mock:([\w.]+):([\w-]+)$/.exec(jws);
  if (!m) throw new Error('not a test receipt');
  return { transactionId: m[2], productId: m[1], type: 'Consumable', environment: 'Mock', revoked: false, appAccountToken: '' };
}

const PORT = Number(process.env.PORT || 8787);
const store = memoryStore();
// `--demo-leaderboard` fills this week's board with made-up guests so the screen can be checked.
if (process.argv.includes('--demo-leaderboard')) {
  const { weekOf, guestName } = require('../src/economy');
  const week = weekOf(Math.floor(Date.now() / 1000));
  const scores = [184250, 96000, 61200, 40000, 40000, 25500, 18800, 12000, 9000, 6400, 4200, 2600];
  scores.forEach((best, i) => {
    const uid = `demo${i}`;
    store.docs.set(`leaderboards/${week}/scores/${uid}`, { name: guestName(uid), best_x100: best, level: 3 + ((i * 7) % 15), at: i });
  });
}
const tokens = new Map(); // token -> uid
const refresh = new Map(); // refresh token -> uid

function issue(uid) {
  const id = 'tok-' + crypto.randomUUID();
  const rt = 'ref-' + crypto.randomUUID();
  tokens.set(id, uid);
  refresh.set(rt, uid);
  return { id, rt };
}

function send(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}

http
  .createServer((req, res) => {
    let data = '';
    req.on('data', (c) => (data += c));
    req.on('end', async () => {
      const url = new URL(req.url, `http://127.0.0.1:${PORT}`);
      try {
        if (url.pathname === '/signUp') {
          const uid = 'fake' + crypto.randomBytes(8).toString('hex');
          const t = issue(uid);
          console.log('sign-up', uid);
          return send(res, 200, { idToken: t.id, refreshToken: t.rt, localId: uid, expiresIn: '3600' });
        }
        if (url.pathname === '/token') {
          const form = new URLSearchParams(data);
          const uid = refresh.get(form.get('refresh_token'));
          if (!uid) return send(res, 400, { error: { message: 'INVALID_REFRESH_TOKEN' } });
          const t = issue(uid);
          console.log('refresh', uid);
          return send(res, 200, { id_token: t.id, refresh_token: t.rt, user_id: uid, expires_in: '3600' });
        }
        const bearer = (req.headers.authorization || '').match(/^Bearer (.+)$/);
        if (url.pathname === '/test/ad_complete') {
          // Stands in for Google's ad-reward callback, which the real server receives from AdMob.
          const uid = bearer && tokens.get(bearer[1]);
          if (!uid) return send(res, 401, { ok: false, error: 'auth' });
          const r = await processAdReward({ store, uid, transactionId: 'ad-' + crypto.randomUUID(), nowMs: Date.now() });
          console.log('ad reward', uid, r.ok ? 'ok' : r.error);
          return send(res, 200, r);
        }
        if (url.pathname.startsWith('/api/')) {
          const uid = bearer && tokens.get(bearer[1]);
          if (!uid) return send(res, 401, { ok: false, error: 'auth' });
          const action = url.pathname.slice(5);
          let args = {};
          try { args = JSON.parse(data || '{}'); } catch { /* empty */ }
          const out = await processAction({ store, uid, action, args, nowMs: Date.now(), randInt: (n) => crypto.randomInt(n), verifyPurchase: mockVerify, accountToken, sms, phoneSecret: 'fake-server-secret' });
          console.log(action, uid, out.body.ok ? 'ok' : out.body.error, out.body.profile ? `coins=${out.body.profile.coins}` : '');
          return send(res, out.status, out.body);
        }
        send(res, 404, { error: 'not found' });
      } catch (e) {
        console.error(e);
        send(res, 500, { ok: false, error: 'server' });
      }
    });
  })
  .listen(PORT, '127.0.0.1', () => console.log(`fake Firebase on http://127.0.0.1:${PORT}`));
