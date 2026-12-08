const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { chromium } = require("playwright");

const ROOT = path.resolve("web-edition/build/web");
const HOST = "127.0.0.1";
const PORT = 4187;
const BASE_URL = `http://${HOST}:${PORT}`;

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".json": "application/json"
};

function createServer() {
  return http.createServer((request, response) => {
    try {
      const requestUrl = new URL(request.url || "/", BASE_URL);
      const decoded = decodeURIComponent(requestUrl.pathname);
      const file = decoded === "/"
        ? path.join(ROOT, "index.html")
        : path.resolve(ROOT, `.${decoded}`);

      if (file !== path.join(ROOT, "index.html") && !file.startsWith(ROOT + path.sep)) {
        response.writeHead(403).end("Forbidden");
        return;
      }
      if (!fs.existsSync(file) || !fs.statSync(file).isFile()) {
        response.writeHead(404).end("Not found");
        return;
      }
      response.writeHead(200, {
        "Content-Type": MIME[path.extname(file).toLowerCase()] || "application/octet-stream",
        "Cache-Control": "no-store",
        "X-Content-Type-Options": "nosniff"
      });
      if (request.method === "HEAD") {
        response.end();
        return;
      }
      fs.createReadStream(file).pipe(response);
    } catch (_error) {
      response.writeHead(400).end("Bad request");
    }
  });
}

function touchPoint(id, x, y) {
  return { id, x, y, radiusX: 3, radiusY: 3, force: 1 };
}

async function touchDrag(cdp, id, start, delta, holdMs = 350) {
  await cdp.send("Input.dispatchTouchEvent", {
    type: "touchStart",
    touchPoints: [touchPoint(id, start.x, start.y)]
  });
  for (let step = 1; step <= 5; step += 1) {
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchMove",
      touchPoints: [touchPoint(
        id,
        start.x + delta.x * step / 5,
        start.y + delta.y * step / 5
      )]
    });
    await new Promise(resolve => setTimeout(resolve, 35));
  }
  await new Promise(resolve => setTimeout(resolve, holdMs));
  const state = await cdp.send("Runtime.evaluate", {
    expression: "window.__GTA_GHIBLI_AUDIT || null",
    returnByValue: true
  });
  await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  return state.result.value;
}

async function main() {
  assert.ok(fs.existsSync(path.join(ROOT, "index.html")), "Missing Web export index.html");
  const server = createServer();
  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(PORT, HOST, resolve);
  });

  let browser;
  let context;
  try {
    browser = await chromium.launch({
      headless: true,
      args: ["--enable-webgl", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=swiftshader", "--no-sandbox"]
    });
    context = await browser.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1,
      isMobile: true,
      hasTouch: true
    });
    const page = await context.newPage();
    const cdp = await context.newCDPSession(page);
    const runtimeErrors = [];
    const externalRequests = [];
    page.on("pageerror", error => runtimeErrors.push(error.message));
    page.on("console", message => {
      if (message.type() === "error") runtimeErrors.push(message.text());
    });
    page.on("request", request => {
      const requestUrl = new URL(request.url());
      if (requestUrl.hostname !== HOST && requestUrl.hostname !== "localhost") {
        externalRequests.push(request.url());
      }
    });
    await page.addInitScript(() => {
      window.addEventListener("contextmenu", event => event.preventDefault());
    });

    const response = await page.goto(BASE_URL, { waitUntil: "domcontentloaded", timeout: 30000 });
    assert.equal(response && response.status(), 200, "Web game did not return HTTP 200");
    await page.waitForSelector("canvas", { state: "visible", timeout: 90000 });
    await page.waitForFunction(() => {
      const canvas = document.querySelector("canvas");
      return !!canvas && canvas.width > 0 && canvas.height > 0;
    }, { timeout: 30000 });
    await page.waitForFunction(() => {
      const audit = window.__GTA_GHIBLI_AUDIT;
      return audit && Number.isFinite(audit.playerX) && Number.isFinite(audit.cameraYaw);
    }, { timeout: 30000 });
    await page.waitForTimeout(10000);

    const renderState = await page.evaluate(() => {
      const canvas = document.querySelector("canvas");
      if (!canvas) return { canvas: false, webgl2: false };
      return {
        canvas: true,
        width: canvas.width,
        height: canvas.height,
        webgl2: !!canvas.getContext("webgl2"),
        title: document.title
      };
    });
    assert.ok(renderState.canvas && renderState.width > 0 && renderState.height > 0, "Godot canvas was not initialized");
    assert.ok(renderState.webgl2, "WebGL 2 context is not available");

    await page.mouse.click(640, 360);
    await page.keyboard.down("w");
    await page.waitForTimeout(350);
    await page.keyboard.up("w");
    await page.mouse.move(600, 350);
    await page.mouse.down({ button: "right" });
    await page.mouse.move(645, 350, { steps: 4 });
    await page.mouse.up({ button: "right" });
    await page.keyboard.press("m");

    const joystickDirections = [
      { name: "up", delta: { x: 0, y: -55 }, axis: "moveY", sign: -1 },
      { name: "down", delta: { x: 0, y: 55 }, axis: "moveY", sign: 1 },
      { name: "left", delta: { x: -55, y: 0 }, axis: "moveX", sign: -1 },
      { name: "right", delta: { x: 55, y: 0 }, axis: "moveX", sign: 1 }
    ];
    let touchId = 10;
    for (const direction of joystickDirections) {
      const before = await page.evaluate(() => ({
        x: window.__GTA_GHIBLI_AUDIT.playerX,
        z: window.__GTA_GHIBLI_AUDIT.playerZ
      }));
      const state = await touchDrag(
        cdp,
        touchId++,
        { x: 110, y: 610 },
        direction.delta,
        400
      );
      assert.ok(state, "Web touch audit bridge did not report state.");
      assert.ok(
        direction.sign * state[direction.axis] > 0.35,
        `Web joystick ${direction.name} did not activate the expected direction: ${JSON.stringify(state)}`
      );
      const after = await page.evaluate(() => ({
        x: window.__GTA_GHIBLI_AUDIT.playerX,
        z: window.__GTA_GHIBLI_AUDIT.playerZ
      }));
      assert.ok(
        Math.hypot(after.x - before.x, after.z - before.z) > 0.12,
        `Web joystick ${direction.name} did not move the player in Chromium.`
      );
    }
    console.log("PASS: Chromium touchscreen joystick moves the Web player up, down, left and right.");

    const cameraDirections = [
      { name: "right", delta: { x: 28, y: 0 }, field: "cameraYaw" },
      { name: "left", delta: { x: -28, y: 0 }, field: "cameraYaw" },
      { name: "down", delta: { x: 0, y: 20 }, field: "cameraPitch" },
      { name: "up", delta: { x: 0, y: -20 }, field: "cameraPitch" }
    ];
    for (const direction of cameraDirections) {
      const before = await page.evaluate(field => window.__GTA_GHIBLI_AUDIT[field], direction.field);
      await touchDrag(cdp, touchId++, { x: 1050, y: 350 }, direction.delta, 100);
      const after = await page.evaluate(field => window.__GTA_GHIBLI_AUDIT[field], direction.field);
      assert.ok(
        Math.abs(after - before) > 0.001,
        `Web camera touch ${direction.name} did not rotate ${direction.field}.`
      );
    }
    console.log("PASS: Chromium touchscreen camera drag responds right, left, down and up.");

    const dualTouchStart = await page.evaluate(() => ({
      x: window.__GTA_GHIBLI_AUDIT.playerX,
      z: window.__GTA_GHIBLI_AUDIT.playerZ,
      yaw: window.__GTA_GHIBLI_AUDIT.cameraYaw
    }));
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchStart",
      touchPoints: [
        touchPoint(101, 110, 610),
        touchPoint(102, 1050, 350)
      ]
    });
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchMove",
      touchPoints: [
        touchPoint(101, 155, 610),
        touchPoint(102, 1080, 350)
      ]
    });
    await page.waitForTimeout(450);
    const dualTouchEnd = await page.evaluate(() => ({
      x: window.__GTA_GHIBLI_AUDIT.playerX,
      z: window.__GTA_GHIBLI_AUDIT.playerZ,
      yaw: window.__GTA_GHIBLI_AUDIT.cameraYaw,
      moveX: window.__GTA_GHIBLI_AUDIT.moveX
    }));
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    assert.ok(Math.hypot(dualTouchEnd.x - dualTouchStart.x, dualTouchEnd.z - dualTouchStart.z) > 0.1,
      "Simultaneous Web joystick touch did not move the player.");
    assert.ok(Math.abs(dualTouchEnd.yaw - dualTouchStart.yaw) > 0.001,
      "Simultaneous camera touch did not rotate the camera.");
    assert.ok(dualTouchEnd.moveX > 0.25, "Simultaneous joystick touch was not held while the camera was moving.");
    console.log("PASS: simultaneous two-finger Web joystick movement and camera orbit work together.");

    assert.deepEqual(externalRequests, [], "The game requested an external network resource");
    assert.deepEqual(runtimeErrors, [], "The browser reported JavaScript/runtime errors");
    await page.screenshot({ path: "/tmp/gta-ghibli-web-edition-smoke.png" });

    console.log("PASS: fresh Web export served from 127.0.0.1.");
    console.log("PASS: Godot canvas and WebGL 2 initialized: " + JSON.stringify(renderState));
    console.log("PASS: keyboard, mouse, touch input, no external requests and no browser runtime errors.");
    console.log("NOTE: browser smoke test is not full-game or cross-browser acceptance.");
  } finally {
    if (context) await context.close();
    if (browser) await browser.close();
    await new Promise(resolve => server.close(resolve));
  }
}

main().catch(error => {
  console.error("FAIL: Web Edition Chromium smoke test.");
  console.error(error && error.stack ? error.stack : error);
  process.exitCode = 1;
});
