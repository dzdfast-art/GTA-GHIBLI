'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler, hasAllowedOrigin, PRODUCTION_HOST } = require('../api/grafana-otlp-test');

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
  return createHandler({ isAuthenticated: () => true, ...options });
}

function request({
  method = 'POST',
  host = 'gta-ghibli-preview.vercel.app',
  origin = 'https://gta-ghibli-preview.vercel.app',
} = {}) {
  return { method, headers: { host, origin } };
}

test('Preview accepts only same-origin HTTPS Vercel preview requests', () => {
  const env = { VERCEL_ENV: 'preview' };
  assert.equal(hasAllowedOrigin(request(), env), true);
  assert.equal(hasAllowedOrigin(request({ origin: 'http://gta-ghibli-preview.vercel.app' }), env), false);
  assert.equal(hasAllowedOrigin(request({ origin: 'https://attacker.vercel.app' }), env), false);
  assert.equal(hasAllowedOrigin(request({ origin: 'https://gta-ghibli-preview.vercel.app.evil.example' }), env), false);
  assert.equal(hasAllowedOrigin({ headers: { host: 'gta-ghibli-preview.vercel.app' } }, env), false);
});

test('Production accepts only the canonical Production host with exact HTTPS same-origin', () => {
  const env = { VERCEL_ENV: 'production' };
  const valid = request({ host: PRODUCTION_HOST, origin: 'https://' + PRODUCTION_HOST });
  assert.equal(hasAllowedOrigin(valid, env), true);

  assert.equal(hasAllowedOrigin(request({
    host: PRODUCTION_HOST,
    origin: 'https://attacker.example',
  }), env), false);

  assert.equal(hasAllowedOrigin(request({
    host: 'gta-ghibli-world-git-main-gta-974d.vercel.app',
    origin: 'https://gta-ghibli-world-git-main-gta-974d.vercel.app',
  }), env), false);

  assert.equal(hasAllowedOrigin(request({
    host: PRODUCTION_HOST,
    origin: 'http://' + PRODUCTION_HOST,
  }), env), false);

  assert.equal(hasAllowedOrigin(valid, { VERCEL_ENV: 'development' }), false);
});

test('unauthenticated Production visitors cannot send Grafana connectivity events', async () => {
  let called = false;
  const env = { VERCEL_ENV: 'production' };
  const handler = createHandler({
    env,
    isAuthenticated: () => false,
    sendLog: async () => { called = true; return { sent: true, status: 204 }; },
  });
  const res = response();

  await handler(request({
    host: PRODUCTION_HOST,
    origin: 'https://' + PRODUCTION_HOST,
  }), res);

  assert.equal(res.statusCode, 404);
  assert.equal(JSON.parse(res.body).reason, 'not_found');
  assert.equal(called, false);
});

test('non-POST requests are rejected without attempting export', async () => {
  let called = false;
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview' },
    sendLog: async () => { called = true; return { sent: true, status: 204 }; },
    idFactory: () => 'test-id',
  });
  const res = response();

  await handler(request({ method: 'GET' }), res);

  assert.equal(res.statusCode, 405);
  assert.equal(res.headers.allow, 'POST');
  assert.equal(called, false);
});

test('accepted Production test log returns a correlation marker and no credentials', async () => {
  let observed;
  const secret = 'server-only-secret-token';
  const env = {
    VERCEL_ENV: 'production',
    GRAFANA_LOKI_TOKEN: secret,
    GRAFANA_OTLP_USER: 'instance-id',
  };
  const handler = createTestHandler({
    env,
    isAuthenticated: () => true,
    idFactory: () => 'fixed-correlation-id',
    sendLog: async (record, options) => {
      observed = { record, env: options.env };
      return { sent: true, status: 204 };
    },
  });
  const res = response();

  await handler(request({
    host: PRODUCTION_HOST,
    origin: 'https://' + PRODUCTION_HOST,
  }), res);

  const data = JSON.parse(res.body);
  assert.equal(res.statusCode, 200);
  assert.equal(data.ok, true);
  assert.equal(data.receiverStatus, 204);
  assert.equal(data.environment, 'production');
  assert.equal(data.marker, 'gta-ghibli-otlp-fixed-correlation-id');
  assert.equal(observed.record.eventName, 'grafana.connectivity_test');
  assert.equal(observed.record.attributes['deployment.environment'], 'production');
  assert.match(observed.record.message, /fixed-correlation-id/);
  assert.equal(observed.env.GRAFANA_LOKI_TOKEN, secret);
  assert.doesNotMatch(res.body, /server-only-secret-token|instance-id/);
});

test('missing Production credentials return 503 and no false success', async () => {
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'production' },
    idFactory: () => 'not-configured',
    sendLog: async () => ({ sent: false, reason: 'not_configured' }),
  });
  const res = response();

  await handler(request({
    host: PRODUCTION_HOST,
    origin: 'https://' + PRODUCTION_HOST,
  }), res);

  assert.equal(res.statusCode, 503);
  assert.equal(JSON.parse(res.body).ok, false);
  assert.equal(JSON.parse(res.body).reason, 'not_configured');
});

test('Grafana receiver rejection returns 502 and does not claim acceptance', async () => {
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'production' },
    idFactory: () => 'rejected',
    sendLog: async () => ({ sent: false, status: 401 }),
  });
  const res = response();

  await handler(request({
    host: PRODUCTION_HOST,
    origin: 'https://' + PRODUCTION_HOST,
  }), res);

  assert.equal(res.statusCode, 502);
  assert.equal(JSON.parse(res.body).ok, false);
  assert.equal(JSON.parse(res.body).reason, 'grafana_rejected_or_unreachable');
});

test('Production environment does not accept a Vercel Preview origin', () => {
  const host = 'gta-ghibli-preview.vercel.app';
  assert.equal(hasAllowedOrigin(request({ host, origin: 'https://' + host }), { VERCEL_ENV: 'production' }), false);
});
