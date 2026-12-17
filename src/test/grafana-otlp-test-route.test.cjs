'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler, hasValidPreviewOrigin } = require('../api/grafana-otlp-test');

function response() {
  return {
    headers: {},
    statusCode: 0,
    body: '',
    setHeader(k, v) { this.headers[k.toLowerCase()] = v; },
    end(body) { this.body = body || ''; },
  };
}

function createTestHandler(options = {}) {
  return createTestHandler({ isAuthenticated: () => true, ...options });
}

function request(method = 'POST', origin = 'https://gta-ghibli-preview.vercel.app') {
  return {
    method,
    headers: {
      host: 'gta-ghibli-preview.vercel.app',
      origin,
    },
  };
}

test('acceptance endpoint is restricted to same-origin HTTPS Vercel Preview requests', () => {
  const env = { VERCEL_ENV: 'preview' };
  assert.equal(hasValidPreviewOrigin(request(), env), true);
  assert.equal(hasValidPreviewOrigin(request('POST', 'http://gta-ghibli-preview.vercel.app'), env), false);
  assert.equal(hasValidPreviewOrigin(request('POST', 'https://attacker.vercel.app'), env), false);
  assert.equal(hasValidPreviewOrigin(request('POST', 'https://gta-ghibli-preview.vercel.app.evil.example'), env), false);
  assert.equal(hasValidPreviewOrigin({ method: 'POST', headers: { host: 'gta-ghibli-preview.vercel.app' } }, env), false);
  assert.equal(hasValidPreviewOrigin(request(), { VERCEL_ENV: 'production' }), false);
});

test('unauthenticated visitors cannot send Grafana connectivity events', async () => {
  let called = false;
  const handler = createHandler({
    env: { VERCEL_ENV: 'preview' },
    isAuthenticated: () => false,
    sendLog: async () => { called = true; return { sent: true, status: 200 }; },
  });
  const res = response();

  await handler(request(), res);

  assert.equal(res.statusCode, 404);
  assert.equal(JSON.parse(res.body).reason, 'not_found');
  assert.equal(called, false);
});

test('non-POST requests are rejected without attempting export', async () => {
  let called = false;
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview' },
    sendLog: async () => { called = true; return { sent: true, status: 200 }; },
    idFactory: () => 'test-id',
  });
  const res = response();
  await handler(request('GET'), res);
  assert.equal(res.statusCode, 405);
  assert.equal(res.headers.allow, 'POST');
  assert.equal(called, false);
});

test('accepted test log returns a correlation marker but never credentials', async () => {
  let observed;
  const secret = 'server-only-secret-token';
  const env = {
    VERCEL_ENV: 'preview',
    GRAFANA_LOKI_TOKEN: secret,
    GRAFANA_OTLP_USER: 'instance-id',
  };
  const handler = createTestHandler({
    env,
    idFactory: () => 'fixed-correlation-id',
    sendLog: async (record, options) => {
      observed = { record, env: options.env };
      return { sent: true, status: 200 };
    },
  });
  const res = response();
  await handler(request(), res);
  const data = JSON.parse(res.body);

  assert.equal(res.statusCode, 200);
  assert.equal(data.ok, true);
  assert.equal(data.receiverStatus, 200);
  assert.equal(data.marker, 'gta-ghibli-otlp-fixed-correlation-id');
  assert.equal(observed.record.eventName, 'grafana.connectivity_test');
  assert.match(observed.record.message, /fixed-correlation-id/);
  assert.equal(observed.env.GRAFANA_LOKI_TOKEN, secret);
  assert.doesNotMatch(res.body, /server-only-secret-token|instance-id/);
});

test('missing Preview credentials return 503 and no false success', async () => {
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview' },
    idFactory: () => 'not-configured',
    sendLog: async () => ({ sent: false, reason: 'not_configured' }),
  });
  const res = response();
  await handler(request(), res);
  assert.equal(res.statusCode, 503);
  assert.equal(JSON.parse(res.body).ok, false);
});

test('Grafana receiver rejection returns 502 and does not claim acceptance', async () => {
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview' },
    idFactory: () => 'rejected',
    sendLog: async () => ({ sent: false, status: 401 }),
  });
  const res = response();
  await handler(request(), res);
  assert.equal(res.statusCode, 502);
  assert.equal(JSON.parse(res.body).ok, false);
  assert.equal(JSON.parse(res.body).reason, 'grafana_rejected_or_unreachable');
});

test('cross-origin and production calls are hidden behind a 404', async () => {
  const handler = createTestHandler({ env: { VERCEL_ENV: 'production' }, sendLog: async () => ({ sent: true }) });
  const res = response();
  await handler(request(), res);
  assert.equal(res.statusCode, 404);
  assert.equal(JSON.parse(res.body).reason, 'preview_only');
});
