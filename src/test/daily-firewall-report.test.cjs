'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const {
  buildOtlpPayload,
  fetchDeniedFirewallActions,
  previousUtcDay,
  sumDeniedActions,
} = require('../report/daily-firewall-report.cjs');

test('daily report window is the previous complete UTC day', () => {
  const window = previousUtcDay(new Date('2026-12-14T18:32:00.000Z'));
  assert.equal(new Date(window.startTimestamp).toISOString(), '2026-12-13T00:00:00.000Z');
  assert.equal(new Date(window.endTimestamp).toISOString(), '2026-12-14T00:00:00.000Z');
});

test('firewall report counts deny actions only and excludes IP-level details', () => {
  const result = sumDeniedActions([
    { action: 'deny', action_type: 'custom_rule', count: '4', ruleName: 'deny-sensitive-files', public_ip: '203.0.113.1' },
    { action: 'challenge', action_type: 'bot', count: '9', ruleName: 'bot-protection' },
    { action: 'deny', action_type: 'system', count: '3' },
  ]);
  assert.equal(result.total, 7);
  assert.deepEqual(result.byType, { custom_rule: 4, system: 3 });
  assert.equal(Object.prototype.hasOwnProperty.call(result, 'public_ip'), false);
});

test('firewall report paginates all denied action pages using the returned cursor', async () => {
  const requested = [];
  const pages = [
    { actions: [{ action: 'deny', action_type: 'custom_rule', count: '2' }], pagination: { next: 'cursor-2' } },
    { actions: [{ action: 'deny', action_type: 'system', count: '5' }], pagination: {} },
  ];

  const result = await fetchDeniedFirewallActions({
    token: 'test-token',
    startTimestamp: 1000,
    endTimestamp: 2000,
    fetchImpl: async (url, options) => {
      requested.push({ url: String(url), options });
      const data = pages.shift();
      return { ok: true, async json() { return data; } };
    },
  });

  assert.equal(result.total, 7);
  assert.equal(requested.length, 2);
  assert.match(requested[0].url, /action=deny/);
  assert.match(requested[1].url, /cursor=cursor-2/);
  assert.equal(requested[0].options.headers.Authorization, 'Bearer test-token');
});

test('firewall report refuses an incomplete or unauthorized API response', async () => {
  await assert.rejects(
    fetchDeniedFirewallActions({
      token: 'test-token',
      startTimestamp: 1000,
      endTimestamp: 2000,
      fetchImpl: async () => ({ ok: false, status: 403 }),
    }),
    /HTTP 403/,
  );
  await assert.rejects(
    fetchDeniedFirewallActions({
      token: 'test-token',
      startTimestamp: 1000,
      endTimestamp: 2000,
      fetchImpl: async () => ({ ok: true, async json() { return {}; } }),
    }),
    /actions array/,
  );
});

test('daily report emits OTLP JSON with a count and no source IP fields', () => {
  const payload = buildOtlpPayload({ date: '2026-12-13', totalDenied: 12 }, 1800000000000);
  const record = payload.resourceLogs[0].scopeLogs[0].logRecords[0];
  const count = record.attributes.find((item) => item.key === 'firewall.denied_request_count');
  assert.equal(count.value.intValue, '12');
  assert.match(record.body.stringValue, /12 denied requests/);
  assert.doesNotMatch(JSON.stringify(payload), /public_ip|203\\.0\\.113/);
});
