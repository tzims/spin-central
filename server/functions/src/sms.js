'use strict';
// Text-message verification codes. The provider sends and checks the 6-digit code itself,
// so codes are never stored in our database.
//
// Production: Twilio Verify (set TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_VERIFY_SID).
// Tests and the local fake server: fakeSms(), where the code is always 123456.

function twilioVerify({ accountSid, authToken, serviceSid, fetchImpl = fetch }) {
  const base = `https://verify.twilio.com/v2/Services/${serviceSid}`;
  const auth = 'Basic ' + Buffer.from(`${accountSid}:${authToken}`).toString('base64');
  const post = async (path, form) => {
    const res = await fetchImpl(base + path, {
      method: 'POST',
      headers: { Authorization: auth, 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams(form).toString(),
    });
    const body = await res.json().catch(() => ({}));
    return { status: res.status, body };
  };
  return {
    async start(phone) {
      const r = await post('/Verifications', { To: phone, Channel: 'sms' });
      if (r.status >= 300) throw new Error(`twilio start ${r.status} ${r.body.code || ''}`);
    },
    async check(phone, code) {
      const r = await post('/VerificationCheck', { To: phone, Code: code });
      if (r.status === 404) return false; // expired or too many tries
      if (r.status >= 300) throw new Error(`twilio check ${r.status} ${r.body.code || ''}`);
      return r.body.status === 'approved';
    },
  };
}

function fakeSms() {
  const sent = [];
  return {
    sent,
    async start(phone) {
      sent.push(phone);
    },
    async check(phone, code) {
      return sent.includes(phone) && code === '123456';
    },
  };
}

function fromEnv(env = process.env) {
  if (env.TWILIO_ACCOUNT_SID && env.TWILIO_AUTH_TOKEN && env.TWILIO_VERIFY_SID) {
    return twilioVerify({ accountSid: env.TWILIO_ACCOUNT_SID, authToken: env.TWILIO_AUTH_TOKEN, serviceSid: env.TWILIO_VERIFY_SID });
  }
  return null; // phone linking reports "sms_unavailable" until a provider is set up
}

module.exports = { twilioVerify, fakeSms, fromEnv };
