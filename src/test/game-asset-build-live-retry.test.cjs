'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const {
  MAX_RETRY_AFTER_MS,
  RETRY_DELAYS_MS,
  fetchBlobWithBackoff,
  retryDelayMs,
  safeHeader,
} = require('./game-asset-build-live.cjs');

function response(status, headers = {}) {
  let cancelled = false;
  return {
    status,
    headers: { get(name) { return headers[name.toLowerCase()] || null; } },
    body: { async cancel() { cancelled = true; } },
    get cancelled() { return cancelled; },
  };
}

test('Blob 429 retry returns the first non-429 response and uses bounded backoff', async () => {
  const responses = [response(429), response(429), response(206)];
  const delays = [];
  const requests = [];
  const result = await fetchBlobWithBackoff('private Blob range', 'https://blob.example/object', {
    method: 'GET',
    headers: { Range: 'bytes=0-63' },
  }, {
    fetchImpl: async (url, options) => {
      requests.push({ url, options });
      return responses.shift();
    },
    sleepImpl: async (delay) => delays.push(delay),
  });

  assert.equal(result.status, 206);
  assert.equal(requests.length, 3);
  assert.deepEqual(delays, [2000, 5000]);
  assert.equal(requests[0].options.redirect, 'manual');
  assert.equal(requests[0].options.cache, 'no-store');
  assert.ok(requests[0].options.signal);
  assert.equal(requests[0].options.method, 'GET');
  assert.equal(requests[0].options.headers.Range, 'bytes=0-63');
});

test('Retry-After accepts seconds and HTTP dates but caps every wait at 30 seconds', () => {
  const fixedNow = () => Date.parse('2026-12-16T12:00:00.000Z');
  assert.equal(retryDelayMs(response(429, { 'retry-after': '4' }), 2000, fixedNow), 4000);
  assert.equal(retryDelayMs(response(429, { 'retry-after': '120' }), 2000, fixedNow), MAX_RETRY_AFTER_MS);
  assert.equal(retryDelayMs(response(429, { 'retry-after': '2026-12-16T12:00:03.000Z' }), 2000, fixedNow), 3000);
  assert.equal(retryDelayMs(response(429, { 'retry-after': '2026-12-16T11:00:00.000Z' }), 2000, fixedNow), 1000);
  assert.equal(retryDelayMs(response(429), 7000, fixedNow), 7000);
});

test('persistent HTTP 429 fails after exactly four requests and does not disclose signed URL data', async () => {
  const delays = [];
  let calls = 0;
  await assert.rejects(
    fetchBlobWithBackoff('Private Blob HEAD', 'https://blob.example/object?signature=secret', {
      method: 'HEAD',
    }, {
      fetchImpl: async () => {
        calls += 1;
        return response(429, {
          'retry-after': '1',
          'x-vercel-id': 'iad1::safe-id',
          'content-type': 'text/plain',
        });
      },
      sleepImpl: async (delay) => delays.push(delay),
    }),
    (error) => {
      assert.match(error.message, /after 4 attempts/);
      assert.match(error.message, /Retry-After=1/);
      assert.doesNotMatch(error.message, /signature=secret|blob.example|private-token/);
      return true;
    },
  );

  assert.equal(calls, RETRY_DELAYS_MS.length + 1);
  assert.deepEqual(delays, RETRY_DELAYS_MS);
});

test('non-429 HTTP failures are returned without retrying', async () => {
  let calls = 0;
  const result = await fetchBlobWithBackoff('private Blob HEAD', 'https://blob.example/object', {
    method: 'HEAD',
  }, {
    fetchImpl: async () => { calls += 1; return response(503); },
    sleepImpl: async () => assert.fail('a non-429 response must not be retried'),
  });
  assert.equal(result.status, 503);
  assert.equal(calls, 1);
});

test('network failures use a safe generic message instead of exposing provider URLs or tokens', async () => {
  await assert.rejects(
    fetchBlobWithBackoff('private Blob HEAD', 'https://blob.example/object?signature=secret', {
      method: 'HEAD',
    }, {
      fetchImpl: async () => { throw new Error('secret provider token and signed URL'); },
      sleepImpl: async () => {},
    }),
    (error) => {
      assert.equal(error.message, 'The Vercel build runner could not reach the private Blob endpoint.');
      assert.doesNotMatch(error.message, /secret|signature/);
      return true;
    },
  );
});

test('unsafe response header values are suppressed', () => {
  assert.equal(safeHeader(response(429, { 'x-vercel-id': 'bad value with newline\\nsecret' }), 'x-vercel-id'), 'unavailable');
  assert.equal(safeHeader(response(429, { 'x-vercel-id': 'iad1::safe-id_01' }), 'x-vercel-id'), 'iad1::safe-id_01');
});
