'use strict';

const { fetchWith429Backoff } = require('./_lib/blob-retry');
const { hasValidSession } = require('./_lib/access-session');

const ASSET_PATH = 'gta-ghibli/index.wasm';
const RANGE_END = 63;
const PRODUCTION_HOSTS = new Set([
  'gta-ghibli-world.vercel.app',
  'gta-ghibli-world-gta-974d.vercel.app',
]);

function respond(res, statusCode, data) {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, private, max-age=0');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('X-Frame-Options', 'DENY');
  res.end(JSON.stringify(data));
}

function sameOriginPreview(req, env) {
  if (env.VERCEL_ENV !== 'preview') return false;
  const host = req.headers && req.headers.host;
  const originHeader = req.headers && req.headers.origin;
  if (typeof host !== 'string' || typeof originHeader !== 'string') return false;

  try {
    const origin = new URL(originHeader);
    const hostname = origin.hostname.toLowerCase();
    return origin.protocol === 'https:' &&
      origin.host.toLowerCase() === host.toLowerCase() &&
      hostname.endsWith('.vercel.app') &&
      !PRODUCTION_HOSTS.has(hostname);
  } catch {
    return false;
  }
}

function signedUrlIsForAsset(value, operation) {
  if (typeof value !== 'string' || !value) return false;
  try {
    const url = new URL(value);
    return url.protocol === 'https:' &&
      !url.username &&
      !url.password &&
      !url.port &&
      url.hostname.toLowerCase().endsWith('.private.blob.vercel-storage.com') &&
      decodeURIComponent(url.pathname.replace(/^\/+/, '')) === ASSET_PATH &&
      url.searchParams.has('vercel-blob-delegation') &&
      url.searchParams.has('vercel-blob-signature');
  } catch {
    return false;
  }
}

async function issueSignedUrl(sdk, operation) {
  const issuedAt = Date.now();
  const delegation = await sdk.issueSignedToken({
    pathname: ASSET_PATH,
    operations: [operation],
    validUntil: issuedAt + 10 * 60 * 1000,
  });
  const signed = await sdk.presignUrl(delegation, {
    pathname: ASSET_PATH,
    operation,
    access: 'private',
    validUntil: issuedAt + 5 * 60 * 1000,
  });
  const url = signed && signed.presignedUrl;
  if (!signedUrlIsForAsset(url, operation)) {
    throw new Error('signed_url_validation_failed');
  }
  return url;
}

function createHandler({
  env = process.env,
  loadBlobSdk = () => require('@vercel/blob'),
  fetchImpl = globalThis.fetch,
  sleepImpl,
  isAuthenticated = hasValidSession,
} = {}) {
  return async function blobLiveTest(req, res) {
    if (req.method !== 'POST') {
      res.setHeader('Allow', 'POST');
      respond(res, 405, { ok: false, reason: 'method_not_allowed' });
      return;
    }

    if (!sameOriginPreview(req, env)) {
      respond(res, 404, { ok: false, reason: 'not_found' });
      return;
    }

    if (!isAuthenticated(req, env)) {
      respond(res, 404, { ok: false, reason: 'not_found' });
      return;
    }

    if (!env.BLOB_READ_WRITE_TOKEN) {
      respond(res, 503, { ok: false, reason: 'blob_token_not_configured' });
      return;
    }

    if (typeof fetchImpl !== 'function') {
      respond(res, 503, { ok: false, reason: 'fetch_unavailable' });
      return;
    }

    try {
      const sdk = loadBlobSdk();
      if (!sdk || typeof sdk.issueSignedToken !== 'function' ||
          typeof sdk.presignUrl !== 'function') {
        respond(res, 503, { ok: false, reason: 'blob_sdk_unavailable' });
        return;
      }

      const [headUrl, getUrl] = await Promise.all([
        issueSignedUrl(sdk, 'head'),
        issueSignedUrl(sdk, 'get'),
      ]);

      const retryDependencies = {
        fetchImpl,
        timeoutMs: 5000,
        maxAttempts: 4,
        maxTotalDelayMs: 20000,
      };
      if (sleepImpl) retryDependencies.sleepImpl = sleepImpl;

      const [headResult, getResult] = await Promise.all([
        fetchWith429Backoff(headUrl, { method: 'HEAD' }, retryDependencies),
        fetchWith429Backoff(getUrl, {
          method: 'GET',
          headers: { Range: 'bytes=0-' + RANGE_END },
        }, retryDependencies),
      ]);

      const head = headResult.response;
      const get = getResult.response;

      if (!head || head.status !== 200) {
        try { await head?.body?.cancel(); } catch {}
        try { await get?.body?.cancel(); } catch {}
        respond(res, 502, {
          ok: false,
          stage: 'blob_head',
          httpStatus: head && Number.isInteger(head.status) ? head.status : 0,
          attempts: headResult.attempts,
        });
        return;
      }

      const contentLength = Number(head.headers.get('content-length'));
      const acceptRanges = (head.headers.get('accept-ranges') || '').toLowerCase();
      if (!Number.isSafeInteger(contentLength) || contentLength <= RANGE_END ||
          (acceptRanges && !acceptRanges.includes('bytes'))) {
        try { await get?.body?.cancel(); } catch {}
        respond(res, 502, { ok: false, stage: 'blob_head_metadata_invalid' });
        return;
      }

      if (!get || get.status !== 206) {
        try { await get?.body?.cancel(); } catch {}
        respond(res, 502, {
          ok: false,
          stage: 'blob_range_get',
          httpStatus: get && Number.isInteger(get.status) ? get.status : 0,
          attempts: getResult.attempts,
        });
        return;
      }

      const contentRange = get.headers.get('content-range') || '';
      const rangeMatch = /^bytes 0-63\/([0-9]+)$/i.exec(contentRange);
      if (!rangeMatch || Number(rangeMatch[1]) !== contentLength) {
        try { await get.body?.cancel(); } catch {}
        respond(res, 502, { ok: false, stage: 'blob_content_range_invalid' });
        return;
      }

      const bytes = Buffer.from(await get.arrayBuffer());
      if (bytes.length !== RANGE_END + 1) {
        respond(res, 502, { ok: false, stage: 'blob_range_length_invalid' });
        return;
      }

      const wasmSignatureValid = bytes.subarray(0, 4).equals(
        Buffer.from([0x00, 0x61, 0x73, 0x6d]),
      );
      if (!wasmSignatureValid) {
        respond(res, 502, { ok: false, stage: 'blob_wasm_signature_invalid' });
        return;
      }

      respond(res, 200, {
        ok: true,
        result: 'LIVE_BLOB_ACCEPTANCE=PASS',
        head: { httpStatus: 200, contentLength },
        get: {
          httpStatus: 206,
          contentRange,
          bytesReceived: bytes.length,
          wasmSignature: 'valid',
        },
        attempts: {
          head: headResult.attempts,
          get: getResult.attempts,
        },
      });
    } catch {
      respond(res, 502, { ok: false, reason: 'blob_live_probe_failed' });
    }
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
module.exports.sameOriginPreview = sameOriginPreview;
module.exports.signedUrlIsForAsset = signedUrlIsForAsset;
