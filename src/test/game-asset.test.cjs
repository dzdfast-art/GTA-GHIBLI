'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler, ALLOWED_ASSETS, ASSET_PREFIX } = require('../api/game-asset');

const NOW = 1_800_000_000_000;
const EXPECTED_HOST = 'https://store_abc123.private.blob.vercel-storage.com';

function makeResponse() {
  return {
    headers: {},
    statusCode: 200,
    body: undefined,
    setHeader(name, value) {
      this.headers[name.toLowerCase()] = value;
    },
    end(body) {
      this.body = body;
    },
  };
}

function makeHarness(overrides = {}) {
  const calls = { issue: [], presign: [] };
  const issueSignedToken = overrides.issueSignedToken || (async (options) => {
    calls.issue.push(options);
    return { delegationToken: 'delegation', clientSigningToken: 'signing-key', validUntil: options.validUntil };
  });
  const presignUrl = overrides.presignUrl || (async (token, options) => {
    calls.presign.push({ token, options });
    const path = options.pathname.split('/').map(encodeURIComponent).join('/');
    return {
      presignedUrl: EXPECTED_HOST + '/' + path + '?vercel-blob-delegation=delegation&vercel-blob-signature=signature',
    };
  });
  const handler = createHandler({ issueSignedToken, presignUrl, now: () => NOW, onError: overrides.onError, onLog: overrides.onLog, isAuthenticated: overrides.isAuthenticated || (() => true) });
  return { handler, calls };
}

async function invoke(handler, method, asset) {
  const req = { method, query: asset === undefined ? {} : { asset }, headers: {} };
  const res = makeResponse();
  await handler(req, res);
  return res;
}

test('the route has a fixed allowlist matching the eight deployed browser assets', () => {
  assert.deepEqual(ALLOWED_ASSETS, [
    'index.pck',
    'index.wasm',
    'index.js',
    'index.png',
    'index.icon.png',
    'index.apple-touch-icon.png',
    'index.audio.worklet.js',
    'index.audio.position.worklet.js',
  ]);
  assert.equal(ASSET_PREFIX, 'gta-ghibli/');
});

test('OPTIONS returns 204 without contacting Blob', async () => {
  const { handler, calls } = makeHarness();
  const res = await invoke(handler, 'OPTIONS');

  assert.equal(res.statusCode, 204);
  assert.equal(res.body, undefined);
  assert.equal(calls.issue.length, 0);
  assert.equal(res.headers['access-control-allow-origin'], '*');
  assert.match(res.headers['access-control-allow-headers'], /Range/);
});

test('unsupported methods return 405 and the exact Allow header', async () => {
  const { handler, calls } = makeHarness();
  const res = await invoke(handler, 'POST', 'index.pck');

  assert.equal(res.statusCode, 405);
  assert.equal(res.headers.allow, 'GET, HEAD, OPTIONS');
  assert.equal(calls.issue.length, 0);
});

test('unknown, array-valued, and traversal asset names are rejected', async () => {
  const { handler, calls } = makeHarness();
  for (const asset of ['unknown.pck', '../index.pck', ['index.pck'], 'gta-ghibli/index.pck']) {
    const res = await invoke(handler, 'GET', asset);
    assert.equal(res.statusCode, 404, 'asset ' + JSON.stringify(asset) + ' should be denied');
    assert.equal(res.body, 'Not found');
  }
  assert.equal(calls.issue.length, 0);
});

test('unauthenticated visitors receive 404 before any private Blob signing operation', async () => {
  const { handler, calls } = makeHarness({ isAuthenticated: () => false });
  const res = await invoke(handler, 'GET', 'index.pck');
  assert.equal(res.statusCode, 404);
  assert.equal(res.body, 'Not found');
  assert.equal(calls.issue.length, 0);
  assert.equal(calls.presign.length, 0);
});

test('GET returns a short-lived URL scoped to the exact private Blob object', async () => {
  const { handler, calls } = makeHarness();
  const res = await invoke(handler, 'GET', 'index.wasm');

  assert.equal(res.statusCode, 307);
  assert.equal(res.headers.location, EXPECTED_HOST + '/gta-ghibli/index.wasm?vercel-blob-delegation=delegation&vercel-blob-signature=signature');
  assert.equal(calls.issue.length, 1);
  assert.deepEqual(calls.issue[0], {
    pathname: 'gta-ghibli/index.wasm',
    operations: ['get'],
    validUntil: NOW + 10 * 60 * 1000,
  });
  assert.equal(calls.presign.length, 1);
  assert.deepEqual(calls.presign[0].options, {
    pathname: 'gta-ghibli/index.wasm',
    operation: 'get',
    access: 'private',
    validUntil: NOW + 5 * 60 * 1000,
  });
  assert.equal(res.headers['cache-control'], 'private, no-store, max-age=0');
  assert.equal(res.body, undefined);
});

test('HEAD requests use a HEAD-only delegation and preserve the HEAD redirect', async () => {
  const { handler, calls } = makeHarness();
  const res = await invoke(handler, 'HEAD', 'index.pck');

  assert.equal(res.statusCode, 307);
  assert.deepEqual(calls.issue[0].operations, ['head']);
  assert.equal(calls.issue[0].pathname, 'gta-ghibli/index.pck');
  assert.equal(calls.presign[0].options.operation, 'head');
});

test('each supported asset maps only to its verified private Blob pathname', async () => {
  for (const asset of ALLOWED_ASSETS) {
    const { handler, calls } = makeHarness();
    const res = await invoke(handler, 'GET', asset);
    assert.equal(res.statusCode, 307, asset);
    assert.equal(calls.issue[0].pathname, ASSET_PREFIX + asset);
    assert.equal(calls.presign[0].options.pathname, ASSET_PREFIX + asset);
  }
});

test('unexpected redirect hosts, paths, or unsigned URLs fail closed', async () => {
  const badUrls = [
    'https://evil.example/gta-ghibli/index.pck?vercel-blob-delegation=x&vercel-blob-signature=y',
    EXPECTED_HOST + '/gta-ghibli/other.pck?vercel-blob-delegation=x&vercel-blob-signature=y',
    EXPECTED_HOST + '/gta-ghibli/index.pck',
    'http://store_abc123.private.blob.vercel-storage.com/gta-ghibli/index.pck?vercel-blob-delegation=x&vercel-blob-signature=y',
  ];

  for (const presignedUrl of badUrls) {
    const { handler } = makeHarness({
      presignUrl: async () => ({ presignedUrl }),
    });
    const res = await invoke(handler, 'GET', 'index.pck');
    assert.equal(res.statusCode, 503);
    assert.equal(res.body, 'Game content is temporarily unavailable.');
    assert.equal(res.headers.location, undefined);
  }
});

test('the optional live diagnostic observer receives only allowlisted error metadata', async () => {
  let observed;
  const error = new Error('private-token-and-signed-url-must-not-leak');
  error.code = 'BLOB_AUTH_FAILED';
  error.status = 401;
  const { handler } = makeHarness({
    issueSignedToken: async () => { throw error; },
    onError: (metadata) => { observed = metadata; },
  });
  const res = await invoke(handler, 'GET', 'index.wasm');
  assert.equal(res.statusCode, 503);
  assert.deepEqual(observed, {
    stage: 'issueSignedToken',
    name: 'Error',
    code: 'BLOB_AUTH_FAILED',
    status: 401,
  });
  assert.doesNotMatch(JSON.stringify(observed), /private-token|signed-url/);
});

test('the Grafana log hook records only the main GET package event and never blocks the redirect', async () => {
  const observed = [];
  const { handler } = makeHarness({
    onLog: async (record) => { observed.push(record); },
  });

  const wasm = await invoke(handler, 'GET', 'index.wasm');
  assert.equal(wasm.statusCode, 307);
  assert.equal(observed.length, 0);

  const packageResponse = await invoke(handler, 'GET', 'index.pck');
  assert.equal(packageResponse.statusCode, 307);
  assert.equal(observed.length, 1);
  assert.equal(observed[0].eventName, 'game_asset.signing_success');
  assert.equal(observed[0].severityText, 'INFO');
  assert.equal(observed[0].attributes['asset.name'], 'index.pck');
  assert.equal(observed[0].attributes['asset.operation'], 'get');
});

test('Grafana exporter failures never interrupt game asset delivery', async () => {
  const { handler } = makeHarness({
    onLog: async () => { throw new Error('private Grafana token must not escape'); },
  });

  const response = await invoke(handler, 'GET', 'index.pck');
  assert.equal(response.statusCode, 307);
  assert.ok(response.headers.location);
  assert.doesNotMatch(String(response.body), /private Grafana token/);
});

test('Blob signing failures emit only safe metadata to the Grafana log hook', async () => {
  let observed;
  const { handler } = makeHarness({
    issueSignedToken: async () => {
      const error = new Error('private-token-and-signed-url-must-not-leak');
      error.code = 'BLOB_AUTH_FAILED';
      error.status = 401;
      throw error;
    },
    onLog: async (record) => { observed = record; },
  });

  const response = await invoke(handler, 'GET', 'index.wasm');
  assert.equal(response.statusCode, 503);
  assert.equal(observed.eventName, 'game_asset.signing_failed');
  assert.equal(observed.severityText, 'ERROR');
  assert.equal(observed.attributes['error.stage'], 'issueSignedToken');
  assert.equal(observed.attributes['error.code'], 'BLOB_AUTH_FAILED');
  assert.doesNotMatch(JSON.stringify(observed), /private-token|signed-url/);
});

test('Blob signing failures return a generic 503 without leaking error details', async () => {
  const { handler } = makeHarness({
    issueSignedToken: async () => {
      throw new Error('private-token-should-not-leak');
    },
  });
  const res = await invoke(handler, 'GET', 'index.pck');

  assert.equal(res.statusCode, 503);
  assert.equal(res.body, 'Game content is temporarily unavailable.');
  assert.doesNotMatch(String(res.body), /private-token-should-not-leak/);
});

const fs = require('node:fs');
const path = require('node:path');
const SRC_DIR = path.resolve(__dirname, '..');

test('the homepage checks for an authenticated session before loading Godot', () => {
  const html = fs.readFileSync(path.join(SRC_DIR, 'index.html'), 'utf8');
  assert.equal(html.includes('<script src="index.js"></script>'), false);
  const sessionCheck = html.indexOf("fetch('/api/access'");
  const gameLoader = html.indexOf("loader.src = 'index.js'");
  assert.ok(sessionCheck >= 0);
  assert.ok(gameLoader > sessionCheck);
  assert.equal(html.includes("window.location.replace('/404.html')"), true);
});
test('Vercel routes all allowlisted assets through the session-protected game-asset API', () => {
  const config = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'vercel.json'), 'utf8'));
  assert.equal(config.routes[0].src, '^/$');
  assert.equal(config.routes[0].dest, '/api/site-gate');
  assert.equal(config.routes[0].override, true);

  const assetRoutes = config.routes.filter((route) =>
    typeof route.dest === 'string' && route.dest.startsWith('/api/game-asset?asset='));
  assert.equal(assetRoutes.length, ALLOWED_ASSETS.length);

  for (const asset of ALLOWED_ASSETS) {
    const route = assetRoutes.find((item) => item.dest === '/api/game-asset?asset=' + asset);
    assert.ok(route, 'missing protected route for ' + asset);
    assert.equal(new RegExp(route.src).test('/' + asset), true, 'route did not match ' + asset);
  }

  assert.equal(config.functions['api/game-asset.js'].maxDuration, 60);
});
