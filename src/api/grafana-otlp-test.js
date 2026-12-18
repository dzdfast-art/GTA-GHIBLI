'use strict';

const { randomUUID } = require('node:crypto');
const { sendGrafanaLog } = require('./_lib/grafana-otlp');
const { hasValidSession } = require('./_lib/access-session');

// Production acceptance requests are accepted only on the canonical public
// Production hostname. Preview retains the existing same-origin Vercel rule.
const PRODUCTION_HOST = 'gta-ghibli-world.vercel.app';

function sendJson(res, statusCode, payload) {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, private, max-age=0');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.end(JSON.stringify(payload));
}

function hasAllowedOrigin(req, env = process.env) {
  const host = req && req.headers && req.headers.host;
  const origin = req && req.headers && req.headers.origin;
  if (typeof host !== 'string' || typeof origin !== 'string') return false;

  try {
    const parsed = new URL(origin);
    const normalizedHost = host.toLowerCase();
    if (parsed.protocol !== 'https:' || parsed.host.toLowerCase() !== normalizedHost) {
      return false;
    }

    if (env.VERCEL_ENV === 'preview') {
      return parsed.hostname.toLowerCase().endsWith('.vercel.app');
    }

    if (env.VERCEL_ENV === 'production') {
      return normalizedHost === PRODUCTION_HOST;
    }

    return false;
  } catch {
    return false;
  }
}

function createHandler({
  sendLog = sendGrafanaLog,
  env = process.env,
  idFactory = randomUUID,
  isAuthenticated = hasValidSession,
} = {}) {
  if (typeof sendLog !== 'function' || typeof idFactory !== 'function' ||
      typeof isAuthenticated !== 'function') {
    throw new TypeError('A log sender, ID factory, and session validator are required.');
  }

  return async function grafanaOtlpTestHandler(req, res) {
    if (req.method !== 'POST') {
      res.setHeader('Allow', 'POST');
      sendJson(res, 405, { ok: false, reason: 'method_not_allowed' });
      return;
    }

    if (!hasAllowedOrigin(req, env) || !isAuthenticated(req, env)) {
      sendJson(res, 404, { ok: false, reason: 'not_found' });
      return;
    }

    const marker = 'gta-ghibli-otlp-' + idFactory();
    const environment = env.VERCEL_ENV;
    const record = {
      eventName: 'grafana.connectivity_test',
      severityNumber: 9,
      severityText: 'INFO',
      message: 'GTA-GHIBLI Grafana OTLP connectivity acceptance test ' + marker,
      attributes: {
        'test.id': marker,
        'test.type': 'explicit_connectivity_acceptance',
        'deployment.environment': environment,
      },
    };

    let result;
    try {
      result = await sendLog(record, { env });
    } catch {
      result = { sent: false, reason: 'export_error' };
    }

    if (!result || result.sent !== true) {
      const reason = result && result.reason === 'not_configured'
        ? 'not_configured'
        : 'grafana_rejected_or_unreachable';
      const status = reason === 'not_configured' ? 503 : 502;
      sendJson(res, status, { ok: false, reason, marker });
      return;
    }

    sendJson(res, 200, {
      ok: true,
      receiverStatus: result.status,
      eventName: record.eventName,
      environment,
      marker,
      message: 'Grafana OTLP receiver accepted the test log.',
    });
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
module.exports.hasAllowedOrigin = hasAllowedOrigin;
module.exports.PRODUCTION_HOST = PRODUCTION_HOST;
