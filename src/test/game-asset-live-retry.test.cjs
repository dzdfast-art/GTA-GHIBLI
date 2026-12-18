'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const {
  RETRY_DELAYS_MS,
  fetchWith429Backoff,
  retryAfterMs,
} = require('./lib/blob-retry.cjs');

function mockResponse(status, retryAfter) {
  return {
    status,
    headers: {
      get(name) {
        return name.toLowerCase() === 'retry-after' ? (retryAfter || null) : null;
      },
    },
    body: { async cancel() {} },
  };
}

test('Blob retry retries HTTP 429 and returns the first successful response', async () => {
  const statuses = [429, 429, 206];
  const delays = [];
  let calls = 0;

  const result = await fetchWith429Backoff('https://blob.example/object', {
    method: 'GET',
    headers: { Range: 'bytes=0-63' },
  }, {
    fetchImpl: async () => mockResponse(statuses[calls++]),
    sleepImpl: async (delay) => { delays.push(delay); },
  });

  assert.equal(result.response.status, 206);
  assert.equal(result.attempts, 3);
  assert.equal(calls, 3);
  assert.deepEqual(delays, [2000, 5000]);
});

test('Blob retry honors numeric Retry-After while bounding waits to 30 seconds', () => {
  assert.equal(retryAfterMs(mockResponse(429, '4'), 2000), 4000);
  assert.equal(retryAfterMs(mockResponse(429, '120'), 2000), 30000);
  assert.equal(retryAfterMs(mockResponse(429, '0'), 2000), 1000);
  assert.equal(retryAfterMs(mockResponse(429), 7000), 7000);
});

test('Blob retry stops after six total attempts and returns HTTP 429 evidence', async () => {
  const delays = [];
  let calls = 0;

  const result = await fetchWith429Backoff('https://blob.example/object', { method: 'HEAD' }, {
    fetchImpl: async () => { calls += 1; return mockResponse(429); },
    sleepImpl: async (delay) => { delays.push(delay); },
  });

  assert.equal(result.response.status, 429);
  assert.equal(result.attempts, 6);
  assert.equal(calls, 6);
  assert.deepEqual(delays, RETRY_DELAYS_MS);
});

test('Blob retry respects a cumulative wait budget and leaves 429 visible when Retry-After exceeds it', async () => {
  const delays = [];
  let calls = 0;
  const result = await fetchWith429Backoff('https://blob.example/object', { method: 'HEAD' }, {
    fetchImpl: async () => { calls += 1; return mockResponse(429); },
    sleepImpl: async (delay) => { delays.push(delay); },
    maxAttempts: 4,
    maxTotalDelayMs: 20000,
  });

  assert.equal(result.response.status, 429);
  assert.equal(result.attempts, 4);
  assert.equal(calls, 4);
  assert.deepEqual(delays, [2000, 5000, 10000]);
});

test('Blob retry preserves caller method and headers while enforcing no-store/manual redirects', async () => {
  let captured;
  await fetchWith429Backoff('https://blob.example/object', {
    method: 'HEAD',
    headers: { 'x-test': 'safe' },
  }, {
    fetchImpl: async (url, options) => {
      captured = { url, options };
      return mockResponse(200);
    },
  });

  assert.equal(captured.url, 'https://blob.example/object');
  assert.equal(captured.options.method, 'HEAD');
  assert.equal(captured.options.headers['x-test'], 'safe');
  assert.equal(captured.options.redirect, 'manual');
  assert.equal(captured.options.cache, 'no-store');
  assert.ok(captured.options.signal);
});
