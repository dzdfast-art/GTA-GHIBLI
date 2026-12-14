'use strict';

// Live integration check for the deployed Vercel rewrite -> API -> private Blob path.
// This script performs read-only requests and never prints signed URLs or secrets.

const PRODUCTION_HOSTS = new Set([
  'gta-ghibli-world.vercel.app',
  'gta-ghibli-world-gta-974d.vercel.app',
]);
const ASSET = 'index.wasm';
const EXPECTED_BLOB_PATH = 'gta-ghibli/' + ASSET;
const RANGE_END = 63;
const { fetchWith429Backoff } = require('./lib/blob-retry.cjs');

function fail(message) {
  throw new Error(message);
}

function loadPreviewBase() {
  const raw = process.env.GAME_ASSET_LIVE_BASE_URL;
  if (!raw) {
    fail('Set GAME_ASSET_LIVE_BASE_URL to an isolated Vercel Preview deployment URL.');
  }

  let base;
  try {
    base = new URL(raw);
  } catch {
    fail('GAME_ASSET_LIVE_BASE_URL is not a valid URL.');
  }

  const host = base.hostname.toLowerCase();
  if (
    base.protocol !== 'https:' ||
    base.username ||
    base.password ||
    base.search ||
    base.hash ||
    (base.pathname !== '/' && base.pathname !== '') ||
    !host.endsWith('.vercel.app') ||
    PRODUCTION_HOSTS.has(host)
  ) {
    fail('Use an HTTPS Vercel Preview deployment hostname, not a production alias.');
  }

  return base.origin;
}

function previewHeaders() {
  const headers = { 'Cache-Control': 'no-cache' };
  const bypass = process.env.VERCEL_AUTOMATION_BYPASS_SECRET;
  if (bypass) {
    headers['x-vercel-protection-bypass'] = bypass;
    headers['x-vercel-set-bypass-cookie'] = 'true';
  }
  return headers;
}

async function safeFetch(label, url, options) {
  let result;
  try {
    result = await fetchWith429Backoff(url, options);
  } catch {
    fail(label + ' request failed before receiving an HTTP response (DNS, TLS, or network connectivity).');
  }

  if (result.response && result.response.status === 429) {
    fail(label + ' remained HTTP 429 after ' + result.attempts + ' attempts. The live Blob acceptance check did not pass.');
  }
  return result.response;
}

function describeApiFailure(response, method) {
  if (response.status === 302) {
    return 'Preview returned HTTP 302 from Vercel Deployment Protection. The route and Blob were not reached; use an existing approved automation-bypass secret or test inside the Vercel Preview build.';
  }
  if (response.status === 401 || response.status === 403) {
    return 'Preview returned HTTP ' + response.status + '. Vercel Deployment Protection blocked the request; provide an existing Vercel automation-bypass secret to the workflow.';
  }
  if (response.status === 404) {
    return 'Preview returned HTTP 404 for /' + ASSET + '. Verify that the deployment was built with src as its root and includes src/vercel.json.';
  }
  if (response.status === 429) {
    return 'Preview returned HTTP 429 before Blob access. The live request was rate-limited.';
  }
  if (response.status === 503) {
    return 'The deployed route returned HTTP 503. Real Blob signing failed or the approved object is unavailable; inspect Vercel runtime logs without exposing provider payloads.';
  }
  return 'Expected a 307 signed-Blob redirect for ' + method + ' /' + ASSET + ', received HTTP ' + response.status + '.';
}

async function getSignedBlobUrl(method, base) {
  const routeUrl = base + '/' + ASSET;
  const response = await safeFetch('Preview ' + method, routeUrl, {
    method,
    headers: previewHeaders(),
  });

  if (response.status !== 307) {
    try { await response.body?.cancel(); } catch {}
    fail(describeApiFailure(response, method));
  }

  const location = response.headers.get('location');
  try { await response.body?.cancel(); } catch {}

  if (!location) {
    fail('The Preview route returned HTTP 307 without a Location header.');
  }

  let blobUrl;
  try {
    blobUrl = new URL(location);
  } catch {
    fail('The Preview route returned a malformed redirect target.');
  }

  const host = blobUrl.hostname.toLowerCase();
  const blobPath = decodeURIComponent(blobUrl.pathname.replace(/^\/+/, ''));
  const hasDelegation = Boolean(blobUrl.searchParams.get('vercel-blob-delegation'));
  const hasSignature = Boolean(blobUrl.searchParams.get('vercel-blob-signature'));

  if (
    blobUrl.protocol !== 'https:' ||
    blobUrl.username ||
    blobUrl.password ||
    blobUrl.port ||
    !host.endsWith('.private.blob.vercel-storage.com') ||
    blobPath !== EXPECTED_BLOB_PATH ||
    !hasDelegation ||
    !hasSignature
  ) {
    fail('The Preview route did not return a signed URL for the exact private Blob object. An access-protection redirect may also cause this result.');
  }

  return blobUrl;
}

async function verifyLiveBlobGet(base) {
  const signedUrl = await getSignedBlobUrl('GET', base);
  const response = await safeFetch('Private Blob GET', signedUrl.toString(), {
    method: 'GET',
    headers: { Range: 'bytes=0-' + RANGE_END },
  });

  if (response.status === 429) {
    try { await response.body?.cancel(); } catch {}
    fail('Private Blob returned HTTP 429 for the byte-range GET. Live Blob acceptance failed due to rate limiting.');
  }
  if (response.status !== 206) {
    try { await response.body?.cancel(); } catch {}
    fail('Private Blob GET returned HTTP ' + response.status + '; expected 206 Partial Content for bytes 0-' + RANGE_END + '.');
  }

  const contentRange = response.headers.get('content-range') || '';
  const rangeMatch = /^bytes 0-63\/([0-9]+)$/i.exec(contentRange);
  if (!rangeMatch || Number(rangeMatch[1]) <= RANGE_END) {
    try { await response.body?.cancel(); } catch {}
    fail('Private Blob returned an invalid Content-Range header.');
  }

  const bytes = Buffer.from(await response.arrayBuffer());
  if (bytes.length !== RANGE_END + 1) {
    fail('Private Blob returned ' + bytes.length + ' bytes; expected exactly 64 bytes.');
  }

  // WebAssembly files begin with the four-byte magic sequence 00 61 73 6d.
  if (!bytes.subarray(0, 4).equals(Buffer.from([0x00, 0x61, 0x73, 0x6d]))) {
    fail('The private Blob object does not begin with the WebAssembly magic bytes.');
  }

  return {
    bytes: bytes.length,
    total: Number(rangeMatch[1]),
    contentRange,
  };
}

async function verifyLiveBlobHead(base) {
  const signedUrl = await getSignedBlobUrl('HEAD', base);
  const response = await safeFetch('Private Blob HEAD', signedUrl.toString(), {
    method: 'HEAD',
  });

  if (response.status === 429) {
    fail('Private Blob returned HTTP 429 for HEAD. Live Blob acceptance failed due to rate limiting.');
  }
  if (response.status !== 200) {
    fail('Private Blob HEAD returned HTTP ' + response.status + '; expected HTTP 200.');
  }

  const contentLength = Number(response.headers.get('content-length'));
  if (!Number.isSafeInteger(contentLength) || contentLength <= RANGE_END) {
    fail('Private Blob HEAD did not provide a valid Content-Length greater than 64 bytes.');
  }

  const acceptRanges = (response.headers.get('accept-ranges') || '').toLowerCase();
  if (!acceptRanges.includes('bytes')) {
    fail('Private Blob HEAD did not advertise byte-range support.');
  }

  return { contentLength, acceptRanges };
}

async function main() {
  const base = loadPreviewBase();

  console.log('[1/2] Requesting the real Preview rewrite and private Blob byte range...');
  const getResult = await verifyLiveBlobGet(base);
  console.log('[PASS] GET /' + ASSET + ' reached the private Blob object.');
  console.log('[PASS] Range response: ' + getResult.contentRange + '; received ' + getResult.bytes + ' bytes.');
  console.log('[PASS] WebAssembly magic bytes verified.');

  console.log('[2/2] Requesting a separately signed HEAD operation...');
  const headResult = await verifyLiveBlobHead(base);
  console.log('[PASS] HEAD reached the same private Blob object; Content-Length=' + headResult.contentLength + '.');
  console.log('[PASS] Accept-Ranges: ' + headResult.acceptRanges + '.');

  console.log('LIVE_BLOB_ACCEPTANCE=PASS');
}

if (require.main === module) {
  main().catch((error) => {
    console.error('LIVE_BLOB_ACCEPTANCE=FAIL');
    console.error(error && error.message ? error.message : 'Unexpected live Blob acceptance failure.');
    process.exitCode = 1;
  });
}

module.exports = { safeFetch, verifyLiveBlobGet, verifyLiveBlobHead, loadPreviewBase };
