'use strict';

const { appendFileSync } = require('node:fs');

const PROJECT_ID = 'prj_ovOlbFJ85xjhxOFXu0L6ub2N112L';
const TEAM_ID = 'team_kAEjHRBfVSyv2XLzosK1VR3v';
const TEAM_SLUG = 'gta-974d';
const FIREWALL_EVENTS_URL = 'https://api.vercel.com/v1/security/firewall/events';
const OTLP_ENDPOINT = 'https://otlp-gateway-prod-eu-west-8.aws-eu-west-3-0.grafana.net/otlp/v1/logs';

function previousUtcDay(now = new Date()) {
  const end = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
  return { startTimestamp: end - 24 * 60 * 60 * 1000, endTimestamp: end };
}

function sumDeniedActions(actions) {
  if (!Array.isArray(actions)) throw new TypeError('Firewall actions must be an array.');

  let total = 0;
  const byType = Object.create(null);
  const byRule = Object.create(null);

  for (const item of actions) {
    if (!item || typeof item !== 'object') continue;
    const action = String(item.action || '').toLowerCase();
    if (action !== 'deny') continue;

    const count = Number(item.count);
    if (!Number.isSafeInteger(count) || count < 0) {
      throw new TypeError('A firewall action contained an invalid count.');
    }
    total += count;
    if (!Number.isSafeInteger(total)) {
      throw new RangeError('The firewall action count exceeded the safe integer range.');
    }

    const type = /^[A-Za-z0-9_.-]{1,80}$/.test(String(item.action_type || ''))
      ? String(item.action_type)
      : 'unknown';
    const rule = /^[A-Za-z0-9_. -]{1,100}$/.test(String(item.ruleName || ''))
      ? String(item.ruleName)
      : 'unnamed';
    byType[type] = (byType[type] || 0) + count;
    byRule[rule] = (byRule[rule] || 0) + count;
  }

  return { total, byType: Object.fromEntries(Object.entries(byType)), byRule: Object.fromEntries(Object.entries(byRule)) };
}

async function fetchDeniedFirewallActions({
  token,
  projectId = PROJECT_ID,
  teamId = TEAM_ID,
  slug = TEAM_SLUG,
  startTimestamp,
  endTimestamp,
  fetchImpl = globalThis.fetch,
  maxPages = 100,
}) {
  if (!token || typeof token !== 'string') throw new Error('VERCEL_FIREWALL_READ_TOKEN is required.');
  if (typeof fetchImpl !== 'function') throw new TypeError('A fetch implementation is required.');
  if (!Number.isSafeInteger(startTimestamp) || !Number.isSafeInteger(endTimestamp) ||
      startTimestamp >= endTimestamp) {
    throw new TypeError('A valid firewall report time range is required.');
  }

  const allActions = [];
  let cursor;
  const seenCursors = new Set();

  for (let page = 0; page < maxPages; page += 1) {
    const url = new URL(FIREWALL_EVENTS_URL);
    url.searchParams.set('projectId', projectId);
    url.searchParams.set('teamId', teamId);
    url.searchParams.set('slug', slug);
    url.searchParams.set('startTimestamp', String(startTimestamp));
    url.searchParams.set('endTimestamp', String(endTimestamp));
    url.searchParams.set('action', 'deny');
    url.searchParams.set('limit', '100');
    if (cursor) url.searchParams.set('cursor', cursor);

    let response;
    try {
      response = await fetchImpl(url, {
        method: 'GET',
        headers: { Authorization: 'Bearer ' + token, Accept: 'application/json' },
        cache: 'no-store',
        signal: AbortSignal.timeout(20000),
      });
    } catch {
      throw new Error('The Vercel Firewall Events API could not be reached.');
    }

    if (!response || response.ok !== true) {
      const status = response && Number.isInteger(response.status) ? response.status : 0;
      throw new Error('The Vercel Firewall Events API returned HTTP ' + status +
        '. Check that the token can read project firewall events.');
    }

    let data;
    try {
      data = await response.json();
    } catch {
      throw new Error('The Vercel Firewall Events API returned invalid JSON.');
    }

    if (!data || !Array.isArray(data.actions)) {
      throw new Error('The Vercel Firewall Events API response did not contain an actions array.');
    }
    allActions.push(...data.actions);

    const next = data.pagination && data.pagination.next;
    if (!next) return sumDeniedActions(allActions);
    cursor = String(next);
    if (seenCursors.has(cursor)) throw new Error('The Vercel Firewall Events API repeated a pagination cursor.');
    seenCursors.add(cursor);
  }

  throw new Error('The Vercel Firewall Events API exceeded the safe pagination limit.');
}

function buildOtlpPayload(report, now = Date.now()) {
  const timestamp = BigInt(Math.trunc(now)) * 1000000n;
  const date = String(report.date);
  const count = Number(report.totalDenied);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !Number.isSafeInteger(count) || count < 0) {
    throw new TypeError('The daily firewall report is invalid.');
  }

  const attributes = [
    { key: 'event.name', value: { stringValue: 'vercel.firewall.daily_deny_report' } },
    { key: 'report.date', value: { stringValue: date } },
    { key: 'firewall.action', value: { stringValue: 'deny' } },
    { key: 'firewall.denied_request_count', value: { intValue: String(count) } },
    { key: 'vercel.project', value: { stringValue: 'gta-ghibli-world' } },
    { key: 'service.name', value: { stringValue: 'gta-ghibli-world' } },
  ];

  return {
    resourceLogs: [{
      resource: {
        attributes: [
          { key: 'service.name', value: { stringValue: 'gta-ghibli-world' } },
          { key: 'service.namespace', value: { stringValue: 'GTA-GHIBLI' } },
          { key: 'deployment.environment', value: { stringValue: 'daily-report' } },
        ],
      },
      scopeLogs: [{
        scope: { name: 'gta-ghibli.daily-report', version: '1.0.0' },
        logRecords: [{
          timeUnixNano: timestamp.toString(),
          severityNumber: 9,
          severityText: 'INFO',
          body: {
            stringValue: 'Daily Vercel Firewall report for ' + date +
              ': ' + count + ' denied requests.',
          },
          attributes,
        }],
      }],
    }],
  };
}

async function sendReportToGrafana(report, env = process.env, fetchImpl = globalThis.fetch) {
  const username = env.GRAFANA_OTLP_USER;
  const token = env.GRAFANA_LOKI_TOKEN;
  if (!username || !token) throw new Error('GRAFANA_OTLP_USER and GRAFANA_LOKI_TOKEN are required.');
  const endpoint = new URL(OTLP_ENDPOINT);
  if (endpoint.protocol !== 'https:' || !endpoint.hostname.endsWith('.grafana.net') ||
      endpoint.pathname !== '/otlp/v1/logs') {
    throw new Error('The Grafana OTLP endpoint is not allowed.');
  }

  let response;
  try {
    const authorization = 'Basic ' +
      Buffer.from(username + ':' + token, 'utf8').toString('base64');
    response = await fetchImpl(endpoint, {
      method: 'POST',
      headers: {
        Authorization: authorization,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(buildOtlpPayload(report)),
      cache: 'no-store',
      signal: AbortSignal.timeout(15000),
    });
  } catch {
    throw new Error('The Grafana OTLP endpoint could not be reached.');
  }

  if (!response || response.ok !== true) {
    const status = response && Number.isInteger(response.status) ? response.status : 0;
    throw new Error('Grafana OTLP returned HTTP ' + status + ' for the daily report.');
  }
  return response.status;
}

function writeStepSummary(report, startTimestamp, endTimestamp) {
  const file = process.env.GITHUB_STEP_SUMMARY;
  if (!file) return;
  const start = new Date(startTimestamp).toISOString();
  const end = new Date(endTimestamp).toISOString();
  const lines = [
    '## GTA-GHIBLI — Daily Vercel Firewall Report',
    '',
    '- Report date (UTC): **' + report.date + '**',
    '- Window: ' + start + ' to ' + end,
    '- Denied requests: **' + report.totalDenied + '**',
    '- Destination: Grafana Cloud Loki (OTLP)',
  ];
  appendFileSync(file, lines.join('\n') + '\n', { encoding: 'utf8' });
}

async function main(env = process.env) {
  const token = env.VERCEL_FIREWALL_READ_TOKEN;
  const { startTimestamp, endTimestamp } = previousUtcDay();
  const date = new Date(startTimestamp).toISOString().slice(0, 10);
  const counts = await fetchDeniedFirewallActions({
    token,
    startTimestamp,
    endTimestamp,
  });
  const report = { date, totalDenied: counts.total };

  const status = await sendReportToGrafana(report, env);
  writeStepSummary(report, startTimestamp, endTimestamp);
  console.log('DAILY_FIREWALL_REPORT=PASS');
  console.log('REPORT_DATE_UTC=' + date);
  console.log('DENIED_REQUESTS=' + counts.total);
  console.log('GRAFANA_OTLP_HTTP=' + status);
}

if (require.main === module) {
  main().catch((error) => {
    console.error('DAILY_FIREWALL_REPORT=FAIL');
    console.error(error && error.message ? error.message : 'Unexpected daily report failure.');
    process.exitCode = 1;
  });
}

module.exports = {
  buildOtlpPayload,
  fetchDeniedFirewallActions,
  previousUtcDay,
  sendReportToGrafana,
  sumDeniedActions,
  writeStepSummary,
};
