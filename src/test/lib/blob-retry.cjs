'use strict';

const { setTimeout: sleep } = require('node:timers/promises');

const RETRY_DELAYS_MS = [2000, 5000, 10000, 20000, 30000];
const MAX_RETRY_AFTER_MS = 30000;

function retryAfterMs(response, fallbackMs) {
  const raw = response && response.headers && typeof response.headers.get === 'function'
    ? response.headers.get('retry-after')
    : null;

  if (raw && /^[0-9]+(?:\\.[0-9]+)?$/.test(raw)) {
    return Math.min(MAX_RETRY_AFTER_MS, Math.max(1000, Math.ceil(Number(raw) * 1000)));
  }

  if (raw) {
    const timestamp = Date.parse(raw);
    if (Number.isFinite(timestamp)) {
      return Math.min(MAX_RETRY_AFTER_MS, Math.max(1000, timestamp - Date.now()));
    }
  }

  return fallbackMs;
}

async function fetchWith429Backoff(url, options = {}, dependencies = {}) {
  const fetchImpl = dependencies.fetchImpl || globalThis.fetch;
  const sleepImpl = dependencies.sleepImpl || sleep;
  const timeoutMs = Number.isInteger(dependencies.timeoutMs) && dependencies.timeoutMs >= 100
    ? dependencies.timeoutMs
    : 20000;

  if (typeof fetchImpl !== 'function') {
    throw new TypeError('A fetch implementation is required.');
  }
  if (typeof sleepImpl !== 'function') {
    throw new TypeError('A sleep implementation is required.');
  }

  let lastResponse;
  for (let attempt = 0; attempt <= RETRY_DELAYS_MS.length; attempt += 1) {
    const response = await fetchImpl(url, {
      ...options,
      redirect: 'manual',
      cache: 'no-store',
      signal: AbortSignal.timeout(timeoutMs),
    });

    if (!response || response.status !== 429) {
      return { response, attempts: attempt + 1 };
    }

    lastResponse = response;
    try { await response.body?.cancel(); } catch {}

    if (attempt < RETRY_DELAYS_MS.length) {
      const delayMs = retryAfterMs(response, RETRY_DELAYS_MS[attempt]);
      await sleepImpl(delayMs);
    }
  }

  return { response: lastResponse, attempts: RETRY_DELAYS_MS.length + 1 };
}

module.exports = {
  MAX_RETRY_AFTER_MS,
  RETRY_DELAYS_MS,
  fetchWith429Backoff,
  retryAfterMs,
};
