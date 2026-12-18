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

  if (typeof fetchImpl !== 'function') throw new TypeError('A fetch implementation is required.');
  if (typeof sleepImpl !== 'function') throw new TypeError('A sleep implementation is required.');

  const maxAttempts = Number.isInteger(dependencies.maxAttempts) &&
    dependencies.maxAttempts >= 1 && dependencies.maxAttempts <= RETRY_DELAYS_MS.length + 1
    ? dependencies.maxAttempts
    : RETRY_DELAYS_MS.length + 1;
  const maxTotalDelayMs = Number.isInteger(dependencies.maxTotalDelayMs) &&
    dependencies.maxTotalDelayMs >= 0
    ? dependencies.maxTotalDelayMs
    : Number.MAX_SAFE_INTEGER;
  let totalDelayMs = 0;
  let attemptsMade = 0;
  let lastResponse;

  while (attemptsMade < maxAttempts) {
    const response = await fetchImpl(url, {
      ...options,
      redirect: 'manual',
      cache: 'no-store',
      signal: AbortSignal.timeout(timeoutMs),
    });
    attemptsMade += 1;

    if (!response || response.status !== 429) {
      return { response, attempts: attemptsMade };
    }

    lastResponse = response;
    try { await response.body?.cancel(); } catch {}

    if (attemptsMade < maxAttempts) {
      const fallback = RETRY_DELAYS_MS[Math.min(attemptsMade - 1, RETRY_DELAYS_MS.length - 1)];
      const delayMs = retryAfterMs(response, fallback);
      if (totalDelayMs + delayMs > maxTotalDelayMs) break;
      totalDelayMs += delayMs;
      await sleepImpl(delayMs);
    }
  }

  return { response: lastResponse, attempts: attemptsMade };
}

module.exports = {
  MAX_RETRY_AFTER_MS,
  RETRY_DELAYS_MS,
  fetchWith429Backoff,
  retryAfterMs,
};
