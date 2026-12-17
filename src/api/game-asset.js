'use strict';

const ASSET_PREFIX = 'gta-ghibli/';
const DELEGATION_TTL_MS = 10 * 60 * 1000;
const URL_TTL_MS = 5 * 60 * 1000;

const ALLOWED_ASSETS = Object.freeze([
  'index.pck',
  'index.wasm',
  'index.js',
  'index.png',
  'index.icon.png',
  'index.apple-touch-icon.png',
  'index.audio.worklet.js',
  'index.audio.position.worklet.js',
]);
const ASSET_SET = new Set(ALLOWED_ASSETS);
const { hasValidSession } = require('./_lib/access-session');

function setCommonHeaders(res) {
  res.setHeader('Cache-Control', 'private, no-store, max-age=0');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, HEAD, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Range, Content-Type, If-None-Match');
  res.setHeader(
    'Access-Control-Expose-Headers',
    'Accept-Ranges, Content-Length, Content-Range, Content-Type, ETag, Last-Modified',
  );
  res.setHeader('X-Content-Type-Options', 'nosniff');
}

function sendText(res, statusCode, message) {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'text/plain; charset=utf-8');
  res.end(message);
}

function validatePresignedUrl(value, expectedPathname) {
  if (typeof value !== 'string' || value.length === 0) {
    throw new Error('Blob signer returned no URL.');
  }

  const url = new URL(value);
  const host = url.hostname.toLowerCase();
  const pathname = decodeURIComponent(url.pathname.replace(/^\/+/, ''));

  if (
    url.protocol !== 'https:' ||
    url.username !== '' ||
    url.password !== '' ||
    !host.endsWith('.private.blob.vercel-storage.com') ||
    pathname !== expectedPathname ||
    !url.searchParams.has('vercel-blob-delegation') ||
    !url.searchParams.has('vercel-blob-signature')
  ) {
    throw new Error('Blob signer returned an unexpected URL.');
  }

  return url.toString();
}

function safeMetadataValue(value) {
  if (typeof value === 'string' && /^[A-Za-z0-9_.-]{1,80}$/.test(value)) return value;
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  return undefined;
}

function collectSafeErrorMetadata(error, stage) {
  const cause = error && error.cause;
  const values = {
    stage,
    name: safeMetadataValue(error && error.name),
    code: safeMetadataValue(error && error.code),
    status: safeMetadataValue(error && error.status),
    statusCode: safeMetadataValue(error && error.statusCode),
    causeName: safeMetadataValue(cause && cause.name),
    causeCode: safeMetadataValue(cause && cause.code),
    causeStatus: safeMetadataValue(cause && cause.status),
  };
  return Object.fromEntries(Object.entries(values).filter((entry) => entry[1] !== undefined));
}

async function emitLog(onLog, record) {
  if (typeof onLog !== 'function') return;
  try {
    await onLog(record);
  } catch {
    // Telemetry is best-effort and must never change the asset response.
  }
}

function createHandler({ issueSignedToken, presignUrl, now = Date.now, onError, onLog, env = process.env, isAuthenticated = hasValidSession } = {}) {
  if (typeof issueSignedToken !== 'function' || typeof presignUrl !== 'function') {
    throw new TypeError('Blob signing functions are required.');
  }
  if (typeof now !== 'function') {
    throw new TypeError('Clock must be a function.');
  }
  if (onError !== undefined && typeof onError !== 'function') {
    throw new TypeError('Error observer must be a function.');
  }
  if (onLog !== undefined && typeof onLog !== 'function') {
    throw new TypeError('Log exporter must be a function.');
  }
  if (typeof isAuthenticated !== 'function') {
    throw new TypeError('Session validator must be a function.');
  }

  return async function gameAssetHandler(req, res) {
    setCommonHeaders(res);

    if (req.method === 'OPTIONS') {
      res.statusCode = 204;
      res.end();
      return;
    }

    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.setHeader('Allow', 'GET, HEAD, OPTIONS');
      sendText(res, 405, 'Method not allowed');
      return;
    }

    if (!isAuthenticated(req, env)) {
      sendText(res, 404, 'Not found');
      return;
    }

    const requestedAsset = req.query && req.query.asset;
    if (typeof requestedAsset !== 'string' || !ASSET_SET.has(requestedAsset)) {
      sendText(res, 404, 'Not found');
      return;
    }

    const pathname = ASSET_PREFIX + requestedAsset;
    const operation = req.method === 'HEAD' ? 'head' : 'get';
    const issuedAt = Math.floor(now());

    let signingStage = 'issueSignedToken';
    try {
      const delegation = await issueSignedToken({
        pathname,
        operations: [operation],
        validUntil: issuedAt + DELEGATION_TTL_MS,
      });

      signingStage = 'presignUrl';
      const signed = await presignUrl(delegation, {
        pathname,
        operation,
        access: 'private',
        validUntil: issuedAt + URL_TTL_MS,
      });

      const location = validatePresignedUrl(signed && signed.presignedUrl, pathname);

      // One bounded server-side event per game startup package request.
      // No browser bundle or public endpoint ever receives Grafana credentials.
      if (requestedAsset === 'index.pck' && operation === 'get') {
        await emitLog(onLog, {
          eventName: 'game_asset.signing_success',
          severityNumber: 9,
          severityText: 'INFO',
          message: 'The private game startup package was signed successfully.',
          attributes: {
            'asset.name': requestedAsset,
            'asset.operation': operation,
            'http.response.status_code': 307,
          },
        });
      }

      res.statusCode = 307;
      res.setHeader('Location', location);
      res.end();
    } catch (_error) {
      const metadata = collectSafeErrorMetadata(_error, signingStage);

      // Diagnostic observers receive only a strict metadata allowlist.
      // Never pass error messages, request URLs, tokens, or provider response bodies.
      if (onError) {
        try {
          onError(metadata);
        } catch (_observerError) {
          // Diagnostics must never change the route's fail-closed response.
        }
      }

      await emitLog(onLog, {
        eventName: 'game_asset.signing_failed',
        severityNumber: 17,
        severityText: 'ERROR',
        message: 'A private game asset URL could not be signed.',
        attributes: {
          'error.stage': metadata.stage,
          'error.name': metadata.name,
          'error.code': metadata.code,
          'error.status_code': metadata.statusCode || metadata.status,
          'asset.name': requestedAsset,
          'asset.operation': operation,
        },
      });

      console.error('Unable to create a signed URL for an approved game asset.');
      sendText(res, 503, 'Game content is temporarily unavailable.');
    }
  };
}

let defaultHandler;
async function handler(req, res) {
  if (!defaultHandler) {
    // Lazy loading keeps the factory testable without loading production secrets.
    const { issueSignedToken, presignUrl } = require('@vercel/blob');
    const { sendGrafanaLog } = require('./_lib/grafana-otlp');
    defaultHandler = createHandler({
      issueSignedToken,
      presignUrl,
      onLog: sendGrafanaLog,
    });
  }
  return defaultHandler(req, res);
}

module.exports = handler;
module.exports.createHandler = createHandler;
module.exports.ALLOWED_ASSETS = ALLOWED_ASSETS;
module.exports.ASSET_PREFIX = ASSET_PREFIX;
