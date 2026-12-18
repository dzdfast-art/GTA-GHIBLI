'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { Buffer } = require('node:buffer');
const {
  buildOtlpPayload,
  resolveConfig,
  sendGrafanaLog,
} = require('../api/_lib/grafana-otlp');

const SECRET = 'test-only-grafana-access-policy-token';
const ENV = {
  OTEL_EXPORTER_OTLP_LOGS_ENDPOINT:
    'https://otlp-gateway-prod-eu-west-8.aws-eu-west-3-0.grafana.net/otlp/v1/logs',
  GRAFANA_OTLP_USER: '1964636',
  GRAFANA_LOKI_TOKEN: SECRET,
  VERCEL_ENV: 'preview',
  VERCEL_URL: 'gta-ghibli-preview.vercel.app',
  VERCEL_GIT_COMMIT_SHA: '0123456789abcdef',
};

const RECORD = {
  eventName: 'game_asset.signing_success',
  severityNumber: 9,
  severityText: 'INFO',
  message: 'The private game startup package was signed successfully.',
  attributes: {
    'asset.name': 'index.pck',
    'asset.operation': 'get',
    'http.response.status_code': 307,
  },
};

test('Grafana OTLP config accepts the Preview receiver and required credentials', () => {
  const config = resolveConfig(ENV);
  assert.ok(config);
  assert.equal(config.endpoint, ENV.OTEL_EXPORTER_OTLP_LOGS_ENDPOINT);
  assert.equal(config.username, '1964636');
  assert.equal(config.token, SECRET);
});

test('Grafana OTLP config rejects missing secrets and non-Grafana endpoints', () => {
  assert.equal(resolveConfig({ ...ENV, GRAFANA_LOKI_TOKEN: '' }), null);
  assert.equal(resolveConfig({ ...ENV, GRAFANA_OTLP_USER: '' }), null);
  assert.equal(resolveConfig({
    ...ENV,
    OTEL_EXPORTER_OTLP_LOGS_ENDPOINT: 'https://attacker.example/otlp/v1/logs',
  }), null);
  assert.equal(resolveConfig({
    ...ENV,
    OTEL_EXPORTER_OTLP_LOGS_ENDPOINT: 'https://example.grafana.net/other-path',
  }), null);
  assert.equal(resolveConfig({
    ...ENV,
    OTEL_EXPORTER_OTLP_LOGS_ENDPOINT: 'http://example.grafana.net/otlp/v1/logs',
  }), null);
});

test('OTLP payload uses valid JSON shape and excludes all credentials', () => {
  const payload = buildOtlpPayload(RECORD, {
    env: ENV,
    now: () => 1700000000000,
  });
  const resourceLog = payload.resourceLogs[0];
  const scopeLog = resourceLog.scopeLogs[0];
  const log = scopeLog.logRecords[0];

  assert.equal(resourceLog.resource.attributes.find((item) => item.key === 'service.name').value.stringValue,
    'gta-ghibli-world');
  assert.equal(resourceLog.resource.attributes.find((item) => item.key === 'deployment.environment').value.stringValue,
    'preview');
  assert.equal(scopeLog.scope.name, 'gta-ghibli.vercel');
  assert.equal(log.timeUnixNano, '1700000000000000000');
  assert.equal(log.severityNumber, 9);
  assert.equal(log.body.stringValue, RECORD.message);
  assert.equal(log.attributes.find((item) => item.key === 'event.name').value.stringValue,
    RECORD.eventName);
  assert.equal(log.attributes.find((item) => item.key === 'http.response.status_code').value.intValue,
    '307');

  const serialized = JSON.stringify(payload);
  assert.doesNotMatch(serialized, /test-only-grafana-access-policy-token/);
  assert.doesNotMatch(serialized, /1964636/);
});

test('sendGrafanaLog sends OTLP JSON with Basic auth without exposing credentials in body', async () => {
  let captured;
  const result = await sendGrafanaLog(RECORD, {
    env: ENV,
    now: () => 1700000000000,
    fetchImpl: async (url, options) => {
      captured = { url, options };
      return { ok: true, status: 200 };
    },
    logger: { warn() {} },
  });

  assert.deepEqual(result, { sent: true, status: 200 });
  assert.equal(captured.url, ENV.OTEL_EXPORTER_OTLP_LOGS_ENDPOINT);
  assert.equal(captured.options.method, 'POST');
  assert.equal(captured.options.headers['Content-Type'], 'application/json');
  assert.equal(captured.options.headers.Authorization,
    'Basic ' + Buffer.from('1964636:' + SECRET, 'utf8').toString('base64'));

  const body = JSON.parse(captured.options.body);
  assert.equal(body.resourceLogs[0].scopeLogs[0].logRecords[0].body.stringValue,
    RECORD.message);
  assert.doesNotMatch(captured.options.body, /test-only-grafana-access-policy-token/);
});

test('sendGrafanaLog treats receiver errors as best-effort and reports only status', async () => {
  const warnings = [];
  const result = await sendGrafanaLog(RECORD, {
    env: ENV,
    fetchImpl: async () => ({ ok: false, status: 401 }),
    logger: { warn(message) { warnings.push(message); } },
  });

  assert.deepEqual(result, { sent: false, status: 401 });
  assert.equal(warnings.length, 1);
  assert.match(warnings[0], /HTTP status=401/);
  assert.doesNotMatch(warnings[0], /token|1964636|test-only/);
});

test('sendGrafanaLog does not make a network request when Preview credentials are absent', async () => {
  let called = false;
  const result = await sendGrafanaLog(RECORD, {
    env: { ...ENV, GRAFANA_LOKI_TOKEN: '' },
    fetchImpl: async () => { called = true; return { ok: true, status: 200 }; },
    logger: { warn() {} },
  });

  assert.deepEqual(result, { sent: false, reason: 'not_configured' });
  assert.equal(called, false);
});
