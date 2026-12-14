'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const SRC_DIR = path.resolve(__dirname, '..');
const page = fs.readFileSync(path.join(SRC_DIR, '404.html'), 'utf8');
const packageJson = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'package.json'), 'utf8'));

test('the custom 404 page contains the requested Arabic message and right-to-left layout', () => {
  assert.match(page, /<html lang="ar" dir="rtl">/);
  assert.match(page, /<h1>404<\/h1>/);
  assert.match(page, /الصفحة غير موجودة/);
  assert.match(page, /عذرًا، الصفحة التي تبحث عنها غير متاحة\./);
  assert.match(page, /أعد المحاولة لاحقًا\./);
  assert.match(page, /name="robots" content="noindex, nofollow, noarchive"/);
});

test('the 404 page queues Vercel Web Analytics without third-party trackers', () => {
  assert.match(page, /window\.vaq/);
  assert.match(page, /window\.va\('event',\s*\{\s*name:\s*'404'\s*\}\)/);
  assert.match(page, /src="\/_vercel\/insights\/script.js"/);
  assert.doesNotMatch(page, /https?:\/\//i);
});

test('live Blob acceptance is opt-in and no longer blocks dependency installation', () => {
  assert.equal(packageJson.scripts.postinstall, undefined);
  assert.equal(packageJson.scripts['test:blob:live'], 'node test/game-asset-build-live.cjs');
  assert.equal(
    packageJson.scripts.test,
    'node --test test/game-asset.test.cjs test/404-page.test.cjs test/grafana-otlp.test.cjs test/grafana-otlp-test-route.test.cjs'
  );
});
