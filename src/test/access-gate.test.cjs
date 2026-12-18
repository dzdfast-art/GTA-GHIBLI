'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const {
  createSessionToken,
  hasValidSession,
  sessionCookie,
} = require('../api/_lib/access-session');
const { createHandler: createAccessHandler } = require('../api/access');
const { createSuccessfulLoginLogger, EVENT_NAME } = require('../api/_lib/access-audit');
const { createHandler: createSiteGate } = require('../api/site-gate');

const SECRET = 'unit-test-session-secret-that-is-long-enough';
const PASSWORD = 'unit-test-access-password-0123456789';

function response() {
  return {
    headers: {},
    statusCode: 0,
    body: '',
    setHeader(name, value) { this.headers[name.toLowerCase()] = value; },
    end(body) { this.body = body || ''; },
  };
}

test('session cookies are signed, tamper-resistant and expire after the configured lifetime', () => {
  const now = 1_800_000_000_000;
  const token = createSessionToken(SECRET, now);
  const req = { headers: { cookie: sessionCookie(token).split(';')[0] } };

  assert.equal(hasValidSession(req, { GTA_GHIBLI_SESSION_SECRET: SECRET }, now), true);
  assert.equal(hasValidSession(req, { GTA_GHIBLI_SESSION_SECRET: SECRET }, now + 6 * 60 * 60 * 1000 + 1000), false);

  const signaturePart = token.split('.')[1];
  const alteredSignature = (signaturePart[0] === 'A' ? 'B' : 'A') + signaturePart.slice(1);
  const tampered = { headers: { cookie: 'gta_ghibli_session=' + token.split('.')[0] + '.' + alteredSignature } };
  assert.equal(hasValidSession(tampered, { GTA_GHIBLI_SESSION_SECRET: SECRET }, now), false);
  assert.equal(hasValidSession(req, {}, now), false);
});

test('access endpoint audits a valid same-origin password login only after issuing the session', async () => {
  const env = {
    GTA_GHIBLI_ACCESS_PASSWORD: PASSWORD,
    GTA_GHIBLI_SESSION_SECRET: SECRET,
  };
  let auditCount = 0;
  const handler = createAccessHandler({
    env,
    now: () => 1_800_000_000_000,
    auditSuccessfulLogin: async () => { auditCount += 1; },
  });

  const denied = response();
  await handler({
    method: 'POST',
    headers: { host: 'preview.vercel.app', origin: 'https://preview.vercel.app' },
    body: { password: 'wrong-password-value-123456' },
  }, denied);
  assert.equal(denied.statusCode, 401);
  assert.equal(denied.headers['set-cookie'], undefined);
  assert.equal(auditCount, 0);

  const crossOrigin = response();
  await handler({
    method: 'POST',
    headers: { host: 'preview.vercel.app', origin: 'https://attacker.example' },
    body: { password: PASSWORD },
  }, crossOrigin);
  assert.equal(crossOrigin.statusCode, 404);
  assert.equal(crossOrigin.headers['set-cookie'], undefined);
  assert.equal(auditCount, 0);

  const accepted = response();
  await handler({
    method: 'POST',
    headers: { host: 'preview.vercel.app', origin: 'https://preview.vercel.app' },
    body: { password: PASSWORD },
  }, accepted);
  assert.equal(accepted.statusCode, 200);
  assert.deepEqual(JSON.parse(accepted.body), { ok: true, authenticated: true });
  assert.match(accepted.headers['set-cookie'], /HttpOnly/);
  assert.match(accepted.headers['set-cookie'], /Secure/);
  assert.match(accepted.headers['set-cookie'], /SameSite=Strict/);
  assert.match(accepted.headers['set-cookie'], /Path=\//);
  assert.equal(auditCount, 1);
});

test('access endpoint still permits a valid login if the audit writer throws', async () => {
  const handler = createAccessHandler({
    env: {
      GTA_GHIBLI_ACCESS_PASSWORD: PASSWORD,
      GTA_GHIBLI_SESSION_SECRET: SECRET,
    },
    now: () => 1_800_000_000_000,
    auditSuccessfulLogin: async () => { throw new Error('private audit sink failure'); },
  });
  const res = response();
  await handler({
    method: 'POST',
    headers: { host: 'preview.vercel.app', origin: 'https://preview.vercel.app' },
    body: { password: PASSWORD },
  }, res);

  assert.equal(res.statusCode, 200);
  assert.match(res.headers['set-cookie'], /HttpOnly/);
  assert.doesNotMatch(res.body, /private audit sink failure/);
});

test('successful-login logger writes a safe Vercel audit record and forwards the same event to Grafana', async () => {
  const runtimeEntries = [];
  const grafanaEntries = [];
  const env = {
    VERCEL_ENV: 'production',
    GTA_GHIBLI_ACCESS_PASSWORD: PASSWORD,
    GTA_GHIBLI_SESSION_SECRET: SECRET,
  };
  const logger = createSuccessfulLoginLogger({
    env,
    now: () => 1_800_000_000_000,
    runtimeLogger: { info: (entry) => runtimeEntries.push(JSON.parse(entry)) },
    grafanaLogger: async (record, options) => {
      grafanaEntries.push({ record, options });
      return { sent: true, status: 204 };
    },
  });

  const result = await logger();

  assert.deepEqual(result, { sent: true, status: 204 });
  assert.equal(runtimeEntries.length, 1);
  assert.equal(runtimeEntries[0].event_name, EVENT_NAME);
  assert.equal(runtimeEntries[0].severity, 'INFO');
  assert.equal(runtimeEntries[0].attributes['auth.method'], 'password');
  assert.equal(runtimeEntries[0].attributes['auth.result'], 'success');
  assert.equal(runtimeEntries[0].attributes['http.method'], 'POST');
  assert.equal(runtimeEntries[0].attributes['http.route'], '/api/access');
  assert.match(runtimeEntries[0].attributes['event.id'], /^[0-9a-f-]{36}$/i);
  assert.equal(grafanaEntries.length, 1);
  assert.equal(grafanaEntries[0].record.eventName, EVENT_NAME);
  assert.equal(grafanaEntries[0].record.attributes['event.id'], runtimeEntries[0].attributes['event.id']);
  assert.deepEqual(grafanaEntries[0].options.env, env);
  const serialized = JSON.stringify(runtimeEntries[0]) + JSON.stringify(grafanaEntries[0].record);
  assert.doesNotMatch(serialized, new RegExp(PASSWORD));
  assert.doesNotMatch(serialized, new RegExp(SECRET));
  assert.doesNotMatch(serialized, /gta_ghibli_session|token|cookie/i);
});

test('successful-login logger keeps Vercel audit evidence when Grafana is not configured', async () => {
  const runtimeEntries = [];
  const logger = createSuccessfulLoginLogger({
    env: {},
    now: () => 1_800_000_000_000,
    runtimeLogger: { info: (entry) => runtimeEntries.push(JSON.parse(entry)) },
    grafanaLogger: async () => ({ sent: false, reason: 'not_configured' }),
  });

  const result = await logger();

  assert.deepEqual(result, { sent: false, reason: 'not_configured' });
  assert.equal(runtimeEntries.length, 1);
  assert.equal(runtimeEntries[0].event_name, EVENT_NAME);
  assert.equal(runtimeEntries[0].attributes['auth.result'], 'success');
});

test('access status does not disclose the password and recognizes the signed session cookie', async () => {
  const env = {
    GTA_GHIBLI_ACCESS_PASSWORD: PASSWORD,
    GTA_GHIBLI_SESSION_SECRET: SECRET,
  };
  const token = createSessionToken(SECRET, 1_800_000_000_000);
  const handler = createAccessHandler({
    env,
    now: () => 1_800_000_000_000,
    auditSuccessfulLogin: async () => {},
  });
  const res = response();
  await handler({ method: 'GET', headers: { cookie: 'gta_ghibli_session=' + token } }, res);
  assert.equal(res.statusCode, 200);
  assert.deepEqual(JSON.parse(res.body), { authenticated: true });
  assert.doesNotMatch(res.body, new RegExp(PASSWORD));
});

test('root site gate serves the real Arabic 404 with HTTP 404 to anonymous visitors', async () => {
  const html = '<!doctype html><html lang="ar" dir="rtl"><title>404 — الصفحة غير موجودة</title></html>';
  const handler = createSiteGate({
    env: { GTA_GHIBLI_SESSION_SECRET: SECRET },
    validateSession: () => false,
    read404: () => html,
  });
  const res = response();
  await handler({ method: 'GET', headers: {} }, res);

  assert.equal(res.statusCode, 404);
  assert.equal(res.headers['content-type'], 'text/html; charset=utf-8');
  assert.equal(res.body, html);
  assert.match(res.headers['x-robots-tag'], /noindex/);
});

test('anonymous HEAD requests return the same 404 status and headers without a response body', async () => {
  const html = '<!doctype html><html lang="ar" dir="rtl"><title>404 — الصفحة غير موجودة</title></html>';
  const handler = createSiteGate({
    validateSession: () => false,
    read404: () => html,
  });

  for (const path of ['/', '/index.html']) {
    const res = response();
    await handler({ method: 'HEAD', path, query: path === '/index.html' ? { mode: 'game' } : {}, headers: {} }, res);
    assert.equal(res.statusCode, 404, path);
    assert.equal(res.headers['content-type'], 'text/html; charset=utf-8', path);
    assert.match(res.headers['x-robots-tag'], /noindex/, path);
    assert.equal(res.body, '', path);
  }
});

test('direct index.html is server-gated and serves the game only to an authenticated visitor', async () => {
  const html = '<!doctype html><title>GTA GHIBLI game</title>';
  const anonymous = createSiteGate({ validateSession: () => false, read404: () => 'Arabic 404', readGame: () => html });
  const denied = response();
  await anonymous({ method: 'GET', query: { mode: 'game' }, headers: {} }, denied);
  assert.equal(denied.statusCode, 404);
  assert.equal(denied.body, 'Arabic 404');

  const authenticated = createSiteGate({ validateSession: () => true, readGame: () => html });
  const allowed = response();
  await authenticated({ method: 'GET', query: { mode: 'game' }, headers: {} }, allowed);
  assert.equal(allowed.statusCode, 200);
  assert.equal(allowed.headers['content-type'], 'text/html; charset=utf-8');
  assert.equal(allowed.body, html);
});

test('root site gate redirects an authenticated visitor to the game without an open redirect', async () => {
  const handler = createSiteGate({
    validateSession: () => true,
    read404: () => '404',
  });
  const res = response();
  await handler({ method: 'GET', headers: {} }, res);
  assert.equal(res.statusCode, 307);
  assert.equal(res.headers.location, '/index.html');
});

test('Godot loader is deferred until the session status endpoint accepts the visitor', () => {
  const html = fs.readFileSync(path.join(__dirname, '..', 'index.html'), 'utf8');
  assert.doesNotMatch(html, /<script src="index\.js"><\/script>/);
  assert.match(html, /fetch\('\/api\/access'/);
  assert.ok(html.indexOf("fetch('/api/access'") < html.indexOf("loader.src = 'index.js'"));
  assert.match(html, /window\.location\.replace\('\/404\.html'\)/);
});

test('Vercel routes the site root before the existing index file and protects all game assets', () => {
  const config = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'vercel.json'), 'utf8'));
  assert.equal(config.routes[0].src, '^/$');
  assert.equal(config.routes[0].dest, '/api/site-gate');
  assert.equal(config.routes[0].override, true);
  assert.equal(config.routes.length, 10);
  assert.ok(new RegExp(config.routes[1].src).test('/index.html'));
  assert.equal(config.routes[1].dest, '/api/site-gate?mode=game');
  assert.equal(config.routes[1].override, true);
  const pckRoute = config.routes.find((item) => item.dest === '/api/game-asset?asset=index.pck');
  assert.ok(pckRoute);
  assert.equal(new RegExp(pckRoute.src).test('/index.pck'), true);
  assert.equal(config.rewrites, undefined);
});
