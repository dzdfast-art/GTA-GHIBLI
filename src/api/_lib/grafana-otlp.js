'use strict';

const { Buffer } = require('node:buffer');

const DEFAULT_TIMEOUT_MS = 2500;
const EXPECTED_PATH = '/otlp/v1/logs';

function safeText(value, maxLength = 160) {
  if (typeof value !== 'string') return undefined;
  const normalized = value.replace(/[\r\n\t]/g, ' ').trim();
  if (!normalized) return undefined;
  return normalized.slice(0, maxLength);
}

function resolveConfig(env = process.env) {
  const endpointValue = safeText(env.OTEL_EXPORTER_OTLP_LOGS_ENDPOINT, 500);
  const username = safeText(env.GRAFANA_OTLP_USER, 128);
  const token = safeText(env.GRAFANA_LOKI_TOKEN, 4096);

  if (!endpointValue || !username || !token) return null;
  if (/[\r\n]/.test(username) || /[\r\n]/.test(token)) return null;

  let endpoint;
  try {
    endpoint = new URL(endpointValue);
  } catch {
    return null;
  }

  // Restrict outbound telemetry to Grafana Cloud's OTLP logs receiver.
  if (
    endpoint.protocol !== 'https:' ||
    !endpoint.hostname.toLowerCase().endsWith('.grafana.net') ||
    endpoint.port !== '' ||
    endpoint.username !== '' ||
    endpoint.password !== '' ||
    endpoint.pathname !== EXPECTED_PATH ||
    endpoint.search !== '' ||
    endpoint.hash !== ''
  ) {
    return null;
  }

  return { endpoint: endpoint.toString(), username, token };
}

function attribute(key, value) {
  if (value === undefined || value === null || value === '') return null;
  if (typeof value === 'number' && Number.isFinite(value) && Number.isInteger(value)) {
    return { key, value: { intValue: String(value) } };
  }
  const textValue = safeText(String(value), 160);
  return textValue ? { key, value: { stringValue: textValue } } : null;
}

function buildOtlpPayload(record, options = {}) {
  if (!record || typeof record !== 'object') {
    throw new TypeError('A log record is required.');
  }

  const env = options.env || process.env;
  const now = options.now || Date.now;
  const eventName = safeText(record.eventName, 120);
  const message = safeText(record.message, 300);
  const severityNumber = Number(record.severityNumber);
  const severityText = safeText(record.severityText, 16);

  if (!eventName || !message || !Number.isInteger(severityNumber) ||
      severityNumber < 1 || severityNumber > 24 || !severityText) {
    throw new TypeError('The log record is invalid.');
  }

  const timestampMs = Math.trunc(now());
  if (!Number.isSafeInteger(timestampMs) || timestampMs < 0) {
    throw new TypeError('The log timestamp is invalid.');
  }
  const timeUnixNano = (BigInt(timestampMs) * 1000000n).toString();

  const resourceAttributes = [
    attribute('service.name', 'gta-ghibli-world'),
    attribute('service.namespace', 'GTA-GHIBLI'),
    attribute('deployment.environment', safeText(env.VERCEL_ENV, 32) || 'unknown'),
    attribute('deployment.url', safeText(env.VERCEL_URL, 180)),
    attribute('service.version', safeText(env.VERCEL_GIT_COMMIT_SHA, 80)),
  ].filter(Boolean);

  const logAttributes = [
    attribute('event.name', eventName),
  ];

  if (record.attributes && typeof record.attributes === 'object' && !Array.isArray(record.attributes)) {
    for (const [key, value] of Object.entries(record.attributes)) {
      if (/^[a-z][a-z0-9_.-]{0,63}$/.test(key)) {
        const item = attribute(key, value);
        if (item) logAttributes.push(item);
      }
    }
  }

  return {
    resourceLogs: [{
      resource: { attributes: resourceAttributes },
      scopeLogs: [{
        scope: { name: 'gta-ghibli.vercel', version: '1.0.0' },
        logRecords: [{
          timeUnixNano,
          severityNumber,
          severityText,
          body: { stringValue: message },
          attributes: logAttributes,
        }],
      }],
    }],
  };
}

async function sendGrafanaLog(record, options = {}) {
  const env = options.env || process.env;
  const config = resolveConfig(env);
  if (!config) return { sent: false, reason: 'not_configured' };

  const fetchImpl = options.fetchImpl || globalThis.fetch;
  if (typeof fetchImpl !== 'function') {
    return { sent: false, reason: 'fetch_unavailable' };
  }

  const logger = options.logger || console;
  const timeoutMs = Number.isInteger(options.timeoutMs) &&
    options.timeoutMs >= 100 && options.timeoutMs <= 10000
    ? options.timeoutMs
    : DEFAULT_TIMEOUT_MS;

  let payload;
  try {
    payload = buildOtlpPayload(record, { env, now: options.now });
  } catch {
    return { sent: false, reason: 'invalid_record' };
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const authorization = 'Basic ' +
      Buffer.from(config.username + ':' + config.token, 'utf8').toString('base64');
    const response = await fetchImpl(config.endpoint, {
      method: 'POST',
      headers: {
        Authorization: authorization,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });

    if (!response || response.ok !== true) {
      const status = response && Number.isInteger(response.status) ? response.status : 0;
      if (logger && typeof logger.warn === 'function') {
        logger.warn('Grafana OTLP export was rejected; HTTP status=' + status + '.');
      }
      return { sent: false, status };
    }

    return { sent: true, status: response.status };
  } catch {
    if (logger && typeof logger.warn === 'function') {
      logger.warn('Grafana OTLP export failed; network details and credentials were withheld.');
    }
    return { sent: false, reason: 'network_error' };
  } finally {
    clearTimeout(timeout);
  }
}

module.exports = {
  EXPECTED_PATH,
  buildOtlpPayload,
  resolveConfig,
  sendGrafanaLog,
};
