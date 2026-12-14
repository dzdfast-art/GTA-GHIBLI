'use strict';

// Runs inside a Vercel build so it can use the project's Preview Blob credentials.
// This is read-only: it requests 64 bytes and HEAD metadata; it never writes or deletes.

const ASSET = 'index.wasm';
const PATHNAME = 'gta-ghibli/' + ASSET;
const RANGE_END = 63;

function fail(message) {
  throw new Error(message);
}

function makeResponse() {
  return {
    headers: {},
    statusCode: 200,
    body: undefined,
    setHeader(name, value) {
      this.headers[String(name).toLowerCase()] = String(value);
    },
    end(body) {
      this.body = body;
    },
  };
}

async function invokeRealHandler(handler, method) {
  const req = {
    method,
    query: { asset: ASSET },
    headers: {},
  };
  const res = makeResponse();

  await handler(req, res);

  if (res.statusCode !== 307) {
    const diagnostic = signerDiagnostics
      ? ' Signing diagnostics: ' + Object.entries(signerDiagnostics).map(([key, value]) => key + '=' + value).join(', ') + '.'
      : '';
    fail('Real Blob signing through the route handler returned HTTP ' + res.statusCode + '.' + diagnostic);
  }

  const location = res.headers.location;
  if (!location) {
    fail('The route handler returned no signed Blob Location.');
  }

  let url;
  try {
    url = new URL(location);
  } catch {
    fail('The route handler returned an invalid Blob URL.');
  }

  const host = url.hostname.toLowerCase();
  const path = decodeURIComponent(url.pathname.replace(/^\/+/, ''));
  if (
    url.protocol !== 'https:' ||
    url.username ||
    url.password ||
    url.port ||
    !host.endsWith('.private.blob.vercel-storage.com') ||
    path !== PATHNAME ||
    !url.searchParams.has('vercel-blob-delegation') ||
    !url.searchParams.has('vercel-blob-signature')
  ) {
    fail('The route handler did not sign the exact approved private Blob object.');
  }

  return url;
}

async function fetchWithoutFollowingRedirect(url, options) {
  try {
    return await fetch(url, {
      ...options,
      redirect: 'manual',
      cache: 'no-store',
      signal: AbortSignal.timeout(20000),
    });
  } catch {
    fail('The Vercel build runner could not reach the private Blob endpoint.');
  }
}

async function main() {
  // npm postinstall can also run locally or in non-Preview builds.
  // Only the isolated Vercel Preview deployment performs the live transaction.
  if (process.env.VERCEL !== '1' || process.env.VERCEL_ENV !== 'preview') {
    console.log('[SKIP] Live Blob acceptance runs only inside a Vercel Preview build.');
    return;
  }

  if (!process.env.BLOB_READ_WRITE_TOKEN) {
    fail('The Vercel Preview build does not have BLOB_READ_WRITE_TOKEN configured.');
  }

  const { issueSignedToken, presignUrl } = require('@vercel/blob');
  const { createHandler } = require('../api/game-asset');
  let signerDiagnostics;
  const handler = createHandler({
    issueSignedToken,
    presignUrl,
    onError(metadata) { signerDiagnostics = metadata; },
  });

  console.log('[1/2] Creating a real GET-scoped signed URL through the production handler...');
  const getUrl = await invokeRealHandler(handler, 'GET');
  const getResponse = await fetchWithoutFollowingRedirect(getUrl, {
    method: 'GET',
    headers: { Range: 'bytes=0-' + RANGE_END },
  });

  if (getResponse.status === 429) {
    try { await getResponse.body?.cancel(); } catch {}
    fail('The private Blob GET returned HTTP 429.');
  }
  if (getResponse.status !== 206) {
    try { await getResponse.body?.cancel(); } catch {}
    fail('The private Blob GET returned HTTP ' + getResponse.status + '; expected 206 for a 64-byte range.');
  }

  const contentRange = getResponse.headers.get('content-range') || '';
  const match = /^bytes 0-63\/([0-9]+)$/i.exec(contentRange);
  if (!match || Number(match[1]) <= RANGE_END) {
    try { await getResponse.body?.cancel(); } catch {}
    fail('The private Blob GET returned an invalid Content-Range.');
  }

  const bytes = Buffer.from(await getResponse.arrayBuffer());
  if (bytes.length !== RANGE_END + 1) {
    fail('The private Blob GET returned an unexpected number of bytes.');
  }
  if (!bytes.subarray(0, 4).equals(Buffer.from([0x00, 0x61, 0x73, 0x6d]))) {
    fail('The private Blob object does not contain a WebAssembly file signature.');
  }

  console.log('[PASS] The real private Blob returned 64 bytes with a valid WebAssembly signature.');

  console.log('[2/2] Creating and exercising a separate real HEAD-scoped signed URL...');
  const headUrl = await invokeRealHandler(handler, 'HEAD');
  const headResponse = await fetchWithoutFollowingRedirect(headUrl, { method: 'HEAD' });

  if (headResponse.status === 429) {
    fail('The private Blob HEAD returned HTTP 429.');
  }
  if (headResponse.status !== 200) {
    fail('The private Blob HEAD returned HTTP ' + headResponse.status + '; expected 200.');
  }

  const contentLength = Number(headResponse.headers.get('content-length'));
  if (!Number.isSafeInteger(contentLength) || contentLength <= RANGE_END) {
    fail('The private Blob HEAD did not return a valid Content-Length.');
  }

  const acceptRanges = (headResponse.headers.get('accept-ranges') || '').toLowerCase();
  if (acceptRanges && !acceptRanges.includes('bytes')) {
    fail('The private Blob HEAD returned an unexpected Accept-Ranges value.');
  }

  console.log('[PASS] The real private Blob HEAD returned HTTP 200 and Content-Length=' + contentLength + '.');
  console.log('LIVE_BLOB_ACCEPTANCE=PASS');
}

main().catch((error) => {
  // Only print our own allowlisted diagnostic text; never print raw SDK errors.
  console.error('LIVE_BLOB_ACCEPTANCE=FAIL');
  const message = error && typeof error.message === 'string' ? error.message : '';
  console.error(/^[A-Za-z0-9 .,:;=_()\/-]{1,240}$/.test(message) ? message : 'A failure occurred; provider details were withheld.');
  process.exitCode = 1;
});
