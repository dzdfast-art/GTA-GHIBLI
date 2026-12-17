'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler, sameOriginPreview, signedUrlIsForAsset } = require('../api/blob-live-test');

const HOST = 'gta-ghibli-world-preview.vercel.app';
const BLOB_HOST = 'https://store_abc.private.blob.vercel-storage.com';
const SIGNED = BLOB_HOST + '/gta-ghibli/index.wasm?vercel-blob-delegation=d&vercel-blob-signature=s';

function response(status = 200, headers = {}, bytes) {
  return {
    status,
    headers: { get(name) { return headers[name.toLowerCase()] || null; } },
    body: { async cancel() {} },
    async arrayBuffer() { return bytes || new Uint8Array(64).buffer; },
  };
}

function resHarness() {
  return {
    headers: {},
    statusCode: 0,
    body: '',
    setHeader(name, value) { this.headers[name.toLowerCase()] = value; },
    end(value) { this.body = value || ''; },
  };
}

function req(method = 'POST', origin = 'https://' + HOST) {
  return { method, headers: { host: HOST, origin } };
}

function createTestHandler(options = {}) {
  return createTestHandler({ isAuthenticated: () => true, ...options });
}

function sdk() {
  return {
    async issueSignedToken(args) { return { token: 'delegation', args }; },
    async presignUrl(_token, args) {
      return {
        presignedUrl: SIGNED + '&operation=' + args.operation,
      };
    },
  };
}

test('live Blob probe is limited to same-origin HTTPS Preview requests', () => {
  assert.equal(sameOriginPreview(req(), { VERCEL_ENV: 'preview' }), true);
  assert.equal(sameOriginPreview(req(), { VERCEL_ENV: 'production' }), false);
  assert.equal(sameOriginPreview(req('POST', 'https://attacker.example'), { VERCEL_ENV: 'preview' }), false);
  assert.equal(sameOriginPreview(req('POST', 'http://' + HOST), { VERCEL_ENV: 'preview' }), false);
});

test('signed Blob URL must target the exact private WASM object and use HTTPS', () => {
  assert.equal(signedUrlIsForAsset(SIGNED, 'get'), true);
  assert.equal(signedUrlIsForAsset('https://evil.example/gta-ghibli/index.wasm?vercel-blob-delegation=d&vercel-blob-signature=s', 'get'), false);
  assert.equal(signedUrlIsForAsset(BLOB_HOST + '/gta-ghibli/other.wasm?vercel-blob-delegation=d&vercel-blob-signature=s', 'get'), false);
  assert.equal(signedUrlIsForAsset('http://store_abc.private.blob.vercel-storage.com/gta-ghibli/index.wasm?vercel-blob-delegation=d&vercel-blob-signature=s', 'get'), false);
});

test('live probe confirms real private Blob HEAD and 64-byte ranged GET', async () => {
  const env = { VERCEL_ENV: 'preview', BLOB_READ_WRITE_TOKEN: 'test-only-token' };
  const calls = [];
  const wasm = new Uint8Array(64);
  wasm.set([0x00, 0x61, 0x73, 0x6d]);
  const handler = createTestHandler({
    env,
    loadBlobSdk: sdk,
    fetchImpl: async (url, options) => {
      calls.push({ url: String(url), method: options.method });
      if (options.method === 'HEAD') {
        return response(200, { 'content-length': '128', 'accept-ranges': 'bytes' });
      }
      return response(206, { 'content-range': 'bytes 0-63/128' }, wasm.buffer);
    },
    sleepImpl: async () => {},
  });
  const res = resHarness();

  await handler(req(), res);

  const result = JSON.parse(res.body);
  assert.equal(res.statusCode, 200);
  assert.equal(result.ok, true);
  assert.equal(result.head.contentLength, 128);
  assert.equal(result.get.httpStatus, 206);
  assert.equal(result.get.bytesReceived, 64);
  assert.equal(result.get.wasmSignature, 'valid');
  assert.equal(calls.length, 2);
  assert.doesNotMatch(res.body, /private\\.blob|vercel-blob-signature|delegation/);
});

test('live probe retries 429 and succeeds on the next HEAD response', async () => {
  const env = { VERCEL_ENV: 'preview', BLOB_READ_WRITE_TOKEN: 'test-only-token' };
  const calls = { head: 0, get: 0 };
  const handler = createTestHandler({
    env,
    loadBlobSdk: sdk,
    fetchImpl: async (_url, options) => {
      if (options.method === 'HEAD') {
        calls.head += 1;
        return calls.head === 1
          ? response(429, { 'retry-after': '1' })
          : response(200, { 'content-length': '128', 'accept-ranges': 'bytes' });
      }
      calls.get += 1;
      const wasm = new Uint8Array(64);
      wasm.set([0x00, 0x61, 0x73, 0x6d]);
      return response(206, { 'content-range': 'bytes 0-63/128' }, wasm.buffer);
    },
    sleepImpl: async () => {},
  });
  const res = resHarness();

  await handler(req(), res);

  const result = JSON.parse(res.body);
  assert.equal(res.statusCode, 200);
  assert.equal(calls.head, 2);
  assert.equal(result.attempts.head, 2);
});

test('unauthenticated visitors cannot invoke the Blob diagnostic or mint signed test URLs', async () => {
  let called = false;
  const handler = createHandler({
    env: { VERCEL_ENV: 'preview', BLOB_READ_WRITE_TOKEN: 'test-only-token' },
    isAuthenticated: () => false,
    loadBlobSdk: () => { called = true; return sdk(); },
  });
  const res = resHarness();

  await handler(req(), res);

  assert.equal(res.statusCode, 404);
  assert.equal(JSON.parse(res.body).reason, 'not_found');
  assert.equal(called, false);
});

test('missing Blob token returns 503 without attempting network requests', async () => {
  let called = false;
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview' },
    loadBlobSdk: sdk,
    fetchImpl: async () => { called = true; return response(200); },
  });
  const res = resHarness();

  await handler(req(), res);

  assert.equal(res.statusCode, 503);
  assert.equal(JSON.parse(res.body).reason, 'blob_token_not_configured');
  assert.equal(called, false);
});

test('cross-origin, non-Preview and unsupported method requests do not reach Blob', async () => {
  let called = false;
  const handler = createTestHandler({
    env: { VERCEL_ENV: 'preview', BLOB_READ_WRITE_TOKEN: 'test-only-token' },
    loadBlobSdk: () => { called = true; return sdk(); },
  });

  const cross = resHarness();
  await handler(req('POST', 'https://attacker.example'), cross);
  assert.equal(cross.statusCode, 404);

  const production = resHarness();
  await createTestHandler({ env: { VERCEL_ENV: 'production', BLOB_READ_WRITE_TOKEN: 'test-only-token' }, loadBlobSdk: () => { called = true; return sdk(); } })(req(), production);
  assert.equal(production.statusCode, 404);

  const method = resHarness();
  await handler(req('GET'), method);
  assert.equal(method.statusCode, 405);
  assert.equal(called, false);
});
