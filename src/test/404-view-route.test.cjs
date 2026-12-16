'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler, hasAllowedSameOrigin } = require('../api/404-view');

function response() {
  return {
    headers: {},
    statusCode: 0,
    body: '',
    setHeader(name, value) { this.headers[name.toLowerCase()] = value; },
    end(body) { this.body = body || ''; },
  };
}

function request(method = 'POST', host = 'gta-ghibli-world.vercel.app', origin) {
  return {
    method,
    headers: {
      host,
      origin: origin || 'https://' + host,
    },
  };
}

test('404 view event accepts only same-origin HTTPS Vercel Preview or Production requests', () => {
  assert.equal(hasAllowedSameOrigin(request(), { VERCEL_ENV: 'preview' }), true);
  assert.equal(hasAllowedSameOrigin(request(), { VERCEL_ENV: 'production' }), true);
  assert.equal(hasAllowedSameOrigin(request('POST', 'gta-ghibli-world.vercel.app', 'http://gta-ghibli-world.vercel.app'), { VERCEL_ENV: 'preview' }), false);
  assert.equal(hasAllowedSameOrigin(request('POST', 'gta-ghibli-world.vercel.app', 'https://attacker.vercel.app'), { VERCEL_ENV: 'preview' }), false);
  assert.equal(hasAllowedSameOrigin(request('POST', 'gta-ghibli-world.vercel.app.evil.example'), { VERCEL_ENV: 'preview' }), false);
  assert.equal(hasAllowedSameOrigin(request(), { VERCEL_ENV: 'development' }), false);
});

test('valid 404 view request sends a privacy-minimal event to Grafana', async () => {
  let observed;
  const env = { VERCEL_ENV: 'preview' };
  const handler = createHandler({
    env,
    sendLog: async (record, options) => {
      observed = { record, env: options.env };
      return { sent: true, status: 204 };
    },
  });
  const res = response();

  await handler(request(), res);

  assert.equal(res.statusCode, 202);
  assert.deepEqual(JSON.parse(res.body), { ok: true, accepted: true });
  assert.equal(observed.record.eventName, 'site.404.view');
  assert.equal(observed.record.attributes['http.response.status_code'], 404);
  assert.equal(observed.record.attributes['page.type'], 'not_found');
  assert.equal(observed.env, env);
  assert.doesNotMatch(JSON.stringify(observed.record), /ip|user-agent|query|token/i);
  assert.equal(res.headers['cache-control'], 'no-store, private, max-age=0');
});

test('unsupported methods are rejected and no event is sent', async () => {
  let called = false;
  const handler = createHandler({
    env: { VERCEL_ENV: 'preview' },
    sendLog: async () => { called = true; return { sent: true, status: 204 }; },
  });
  const res = response();

  await handler(request('GET'), res);

  assert.equal(res.statusCode, 405);
  assert.equal(res.headers.allow, 'POST');
  assert.equal(called, false);
});

test('cross-origin and non-Vercel-origin requests are hidden without logging', async () => {
  let called = false;
  const handler = createHandler({
    env: { VERCEL_ENV: 'preview' },
    sendLog: async () => { called = true; return { sent: true, status: 204 }; },
  });
  const res = response();

  await handler(request('POST', 'gta-ghibli-world.vercel.app', 'https://evil.example'), res);

  assert.equal(res.statusCode, 404);
  assert.equal(called, false);
});

test('missing Grafana configuration never reports a false acceptance', async () => {
  const handler = createHandler({
    env: { VERCEL_ENV: 'preview' },
    sendLog: async () => ({ sent: false, reason: 'not_configured' }),
  });
  const res = response();

  await handler(request(), res);

  assert.equal(res.statusCode, 503);
  assert.deepEqual(JSON.parse(res.body), { ok: false, reason: 'telemetry_not_configured' });
});
