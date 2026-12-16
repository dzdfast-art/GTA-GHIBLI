'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const packageManifest = require('../package.json');

test('live Blob acceptance remains opt-in and never runs during npm install', () => {
  assert.equal(packageManifest.scripts.postinstall, undefined);
  assert.equal(
    packageManifest.scripts['test:blob:live'],
    'node test/game-asset-build-live.cjs',
  );
});
