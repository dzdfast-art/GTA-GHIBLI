'use strict';

const { safeEqual, createSessionToken, hasValidSession, sessionCookie, clearSessionCookie } =
  require('./_lib/access-session');
const { createSuccessfulLoginLogger } = require('./_lib/access-audit');

function sendJson(res, statusCode, payload) {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, private, max-age=0');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Vary', 'Cookie');
  res.end(JSON.stringify(payload));
}

function hasSameOrigin(req) {
  const host = req && req.headers && req.headers.host;
  const origin = req && req.headers && req.headers.origin;
  if (typeof host !== 'string' || typeof origin !== 'string') return false;
  try {
    const parsed = new URL(origin);
    return parsed.protocol === 'https:' && parsed.host.toLowerCase() === host.toLowerCase();
  } catch {
    return false;
  }
}

function readBody(req) {
  if (req && req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) {
    return req.body;
  }
  if (typeof (req && req.body) === 'string' && req.body.length <= 2048) {
    try { return JSON.parse(req.body); } catch { return null; }
  }
  return null;
}

function createHandler({
  env = process.env,
  now = Date.now,
  validateSession = hasValidSession,
  auditSuccessfulLogin = createSuccessfulLoginLogger({ env, now }),
} = {}) {
  if (typeof auditSuccessfulLogin !== 'function') {
    throw new TypeError('Successful-login audit writer must be a function.');
  }

  return async function accessHandler(req, res) {
    if (req.method === 'GET' || req.method === 'HEAD') {
      const authenticated = validateSession(req, env, now());
      sendJson(res, authenticated ? 200 : 401, { authenticated });
      return;
    }

    if (req.method !== 'POST') {
      res.setHeader('Allow', 'GET, HEAD, POST');
      sendJson(res, 405, { ok: false, reason: 'method_not_allowed' });
      return;
    }

    if (!hasSameOrigin(req)) {
      sendJson(res, 404, { ok: false, reason: 'not_found' });
      return;
    }

    const action = readBody(req);
    if (action && action.logout === true) {
      res.setHeader('Set-Cookie', clearSessionCookie());
      sendJson(res, 200, { ok: true, authenticated: false });
      return;
    }

    const expectedPassword = env.GTA_GHIBLI_ACCESS_PASSWORD;
    const sessionSecret = env.GTA_GHIBLI_SESSION_SECRET;
    const suppliedPassword = action && action.password;
    if (typeof expectedPassword !== 'string' || expectedPassword.length < 24 ||
        typeof sessionSecret !== 'string' || sessionSecret.length < 32) {
      sendJson(res, 503, { ok: false, reason: 'access_not_configured' });
      return;
    }

    if (typeof suppliedPassword !== 'string' || suppliedPassword.length > 128 ||
        !safeEqual(suppliedPassword, expectedPassword)) {
      sendJson(res, 401, { ok: false, reason: 'access_denied' });
      return;
    }

    const token = createSessionToken(sessionSecret, now());
    res.setHeader('Set-Cookie', sessionCookie(token));

    // Record only after password validation and session issuance. Audit failures
    // are fail-open for authentication: they cannot deny an otherwise valid login.
    try {
      await auditSuccessfulLogin();
    } catch {
      // The audit helper is best-effort and must not leak logging errors to clients.
    }

    sendJson(res, 200, { ok: true, authenticated: true });
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
module.exports.hasSameOrigin = hasSameOrigin;
module.exports.readBody = readBody;
