'use strict';

const { randomUUID } = require('node:crypto');
const { sendGrafanaLog } = require('./grafana-otlp');

const EVENT_NAME = 'access.login.success';
const EVENT_MESSAGE = 'Password authentication succeeded; a session was issued.';

function createSuccessfulLoginLogger({
  env = process.env,
  now = Date.now,
  runtimeLogger = console,
  grafanaLogger = sendGrafanaLog,
} = {}) {
  if (typeof now !== 'function') {
    throw new TypeError('Clock must be a function.');
  }
  if (typeof grafanaLogger !== 'function') {
    throw new TypeError('Grafana log exporter must be a function.');
  }

  return async function logSuccessfulLogin() {
    let timestampMs;
    try {
      const candidate = Number(now());
      timestampMs = Number.isFinite(candidate) && candidate >= 0 && candidate <= 8.64e15
        ? Math.trunc(candidate)
        : Date.now();
    } catch {
      timestampMs = Date.now();
    }

    const eventId = randomUUID();
    const occurredAt = new Date(timestampMs).toISOString();
    const attributes = {
      'event.id': eventId,
      'auth.method': 'password',
      'auth.result': 'success',
      'http.method': 'POST',
      'http.route': '/api/access',
    };

    // Vercel Runtime Logs provide an audit fallback even when Grafana
    // credentials are not configured in the Production environment.
    // Keep this allowlist free of passwords, cookies, tokens, IPs and request bodies.
    const runtimeRecord = {
      timestamp: occurredAt,
      event_name: EVENT_NAME,
      severity: 'INFO',
      message: EVENT_MESSAGE,
      attributes,
    };

    try {
      if (runtimeLogger && typeof runtimeLogger.info === 'function') {
        runtimeLogger.info(JSON.stringify(runtimeRecord));
      }
    } catch {
      // Audit output must never turn a valid login into a failed login.
    }

    const grafanaRecord = {
      eventName: EVENT_NAME,
      severityNumber: 9,
      severityText: 'INFO',
      message: EVENT_MESSAGE,
      attributes,
    };

    try {
      return await grafanaLogger(grafanaRecord, {
        env,
        now: () => timestampMs,
      });
    } catch {
      // Runtime logging above remains available if the Grafana export fails.
      return { sent: false, reason: 'export_error' };
    }
  };
}

module.exports = {
  EVENT_NAME,
  createSuccessfulLoginLogger,
};
