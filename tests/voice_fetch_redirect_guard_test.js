"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

async function main() {
  const calls = [];
  const sandbox = {
    fetch(input, init) {
      calls.push({
        input,
        init: init ? Object.assign({}, init) : undefined
      });
      return Promise.resolve({ status: 200 });
    }
  };

  const guardPath = path.join(__dirname, "..", "scripts", "web", "voice_fetch_redirect_guard.js");
  const guardSource = fs.readFileSync(guardPath, "utf8");
  vm.runInNewContext(guardSource, sandbox, { filename: guardPath });

  assert.equal(sandbox.__GTA_GHIBLI_VOICE_FETCH_GUARD__, true);

  await sandbox.fetch("https://resource2.heygen.ai/voices/sample.mp3", {
    method: "GET",
    redirect: "follow"
  });
  assert.equal(calls[0].init.redirect, "error");
  assert.equal(calls[0].init.method, "GET");

  await sandbox.fetch({ url: "https://resource2.heygen.ai/voices/request-object.mp3" }, {
    method: "GET"
  });
  assert.equal(calls[1].init.redirect, "error");

  await sandbox.fetch("https://cdn.example.invalid/game/index.wasm", {
    method: "GET",
    redirect: "follow"
  });
  assert.equal(calls[2].init.redirect, "follow");

  console.log("PASS: approved voice fetches reject redirects; unrelated game fetches keep their original options.");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
