'use strict';

const { sendGrafanaLog } = require('./_lib/grafana-otlp');

const PRODUCTION_HOSTS = new Set([
  'gta-ghibli-world.vercel.app',
  'gta-ghibli-world-gta-974d.vercel.app',
]);

function sendJson(res, statusCode, payload) {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, private, max-age=0');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.end(JSON.stringify(payload));
}

function hasAllowedSameOrigin(req, env) {
  if (env.VERCEL_ENV !== 'preview' && env.VERCEL_ENV !== 'production') return false;

  const hostHeader = req.headers && req.headers.host;
  const originHeader = req.headers && req.headers.origin;
  if (typeof hostHeader !== 'string' || typeof originHeader !== 'string') return false;

  try {
    const origin = new URL(originHeader);
    const host = hostHeader.toLowerCase();
    const hostname = origin.hostname.toLowerCase();

    if (origin.protocol !== 'https:' || origin.host.toLowerCase() !== host) return false;

    const isVercelHost = hostname.endsWith('.vercel.app');
    const isKnownProductionHost = PRODUCTION_HOSTS.has(hostname);
    return isVercelHost || isKnownProductionHost;
  } catch {
    return false;
  }
}

function createHandler({ sendLog = sendGrafanaLog, env = process.env } = {}) {
  if (typeof sendLog !== 'function') {
    throw new TypeError('A Grafana log sender is required.');
  }

  return async function notFoundViewHandler(req, res) {
    if (req.method !== 'POST') {
      res.setHeader('Allow', 'POST');
      sendJson(res, 405, { ok: false, reason: 'method_not_allowed' });
      return;
    }

    if (!hasAllowedSameOrigin(req, env)) {
      sendJson(res, 404, { ok: false, reason: 'not_found' });
      return;
    }

    let result;
    try {
      result = await sendLog({
        eventName: 'site.404.view',
        severityNumber: 9,
        severityText: 'INFO',
        message: 'GTA-GHIBLI custom 404 page was viewed.',
        attributes: {
          'page.type': 'not_found',
          'http.response.status_code': 404,
          'deployment.environment': env.VERCEL_ENV,
        },
      }, { env });
    } catch {
      result = { sent: false, reason: 'export_error' };
    }

    if (!result || result.sent !== true) {
      const reason = result && result.reason === 'not_configured'
        ? 'telemetry_not_configured'
        : 'telemetry_unavailable';
      sendJson(res, 503, { ok: false, reason });
      return;
    }

    sendJson(res, 202, { ok: true, accepted: true });
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
module.exports.hasAllowedSameOrigin = hasAllowedSameOrigin;
