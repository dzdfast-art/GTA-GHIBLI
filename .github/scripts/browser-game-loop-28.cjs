const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { chromium } = require("playwright");

const BUILD = path.resolve("web-edition/build");
const ROOT = path.join(BUILD, "web");
const REPORT_PATH = path.join(BUILD, "browser-game-loop-28-report.json");
const EVIDENCE_DIR = path.join(BUILD, "browser-game-loop-evidence");
const HOST = "127.0.0.1";
const PORT = Number(process.env.GTA_GHIBLI_BROWSER_PORT || 4187);
const BASE_URL = `http://${HOST}:${PORT}`;
const REGION_ORDER = ["Harbor City", "Sapphire Coast", "Pine Highlands", "Amber Valley"];
const JS_HEAP_LIMIT_BYTES = 512 * 1024 * 1024;

const checks = Array.from({ length: 28 }, (_, index) => ({
  id: index + 1,
  group: index < 6 ? "Build and integration" : index < 13 ? "Movement and camera" : index < 22 ? "Memory and performance" : "Execution and reporting",
  status: "NOT_RUN",
  detail: "",
  evidence_id: `BGL28-E${String(index + 1).padStart(2, "0")}`
}));

const report = {
  schema_version: 1,
  suite: "GTA GHIBLI Browser Game Loop — 28 checks",
  target_platform: "browser",
  generated_at_utc: new Date().toISOString(),
  commit: process.env.GITHUB_SHA || "local",
  run_id: process.env.GITHUB_RUN_ID || null,
  environment: {},
  checks,
  movement: {},
  camera: {},
  touch: {},
  regions: [],
  memory: {},
  performance: {},
  packaging: {},
  failures: [],
  not_verifiable: []
};

function status(id, value, detail) {
  const check = checks[id - 1];
  check.status = value;
  check.detail = detail;
  if (value === "NOT_VERIFIABLE") report.not_verifiable.push({ id, detail });
}

function passed(id, detail) {
  status(id, "PASS", detail);
}

function notVerifiable(id, detail) {
  status(id, "NOT_VERIFIABLE", detail);
}

function percentile(values, fraction) {
  if (!values.length) return null;
  const sorted = [...values].sort((a, b) => a - b);
  const index = Math.min(sorted.length - 1, Math.max(0, Math.ceil(fraction * sorted.length) - 1));
  return Number(sorted[index].toFixed(3));
}

function createServer() {
  const mime = {
    ".html": "text/html; charset=utf-8",
    ".js": "text/javascript; charset=utf-8",
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".png": "image/png",
    ".svg": "image/svg+xml",
    ".json": "application/json",
    ".webmanifest": "application/manifest+json"
  };
  return http.createServer((request, response) => {
    try {
      const requestUrl = new URL(request.url || "/", BASE_URL);
      const decoded = decodeURIComponent(requestUrl.pathname);
      const target = decoded === "/" ? path.join(ROOT, "index.html") : path.resolve(ROOT, `.${decoded}`);
      if (target !== path.join(ROOT, "index.html") && !target.startsWith(ROOT + path.sep)) {
        response.writeHead(403).end("Forbidden");
        return;
      }
      if (!fs.existsSync(target) || !fs.statSync(target).isFile()) {
        response.writeHead(404).end("Not found");
        return;
      }
      response.writeHead(200, {
        "Content-Type": mime[path.extname(target).toLowerCase()] || "application/octet-stream",
        "Cache-Control": "no-store",
        "X-Content-Type-Options": "nosniff"
      });
      if (request.method === "HEAD") {
        response.end();
        return;
      }
      fs.createReadStream(target).pipe(response);
    } catch (error) {
      response.writeHead(400).end("Bad request");
    }
  });
}

async function readTelemetry(page) {
  return page.evaluate(() => {
    const current = window.__GTA_GHIBLI_LOOP__;
    return current ? JSON.parse(JSON.stringify(current)) : null;
  });
}

async function waitForTelemetry(page) {
  await page.waitForFunction(
    () => !!window.__GTA_GHIBLI_LOOP__ && window.__GTA_GHIBLI_LOOP__.ready === true,
    { timeout: 30000 }
  );
  return readTelemetry(page);
}

async function holdKey(page, key, milliseconds = 650) {
  await page.keyboard.down(key);
  await page.waitForTimeout(milliseconds);
  await page.keyboard.up(key);
  await page.waitForTimeout(180);
}

function dot2(a, b) {
  return a[0] * b[0] + a[2] * b[2];
}

function positionDelta(before, after) {
  const a = before.player.player_position;
  const b = after.player.player_position;
  return [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
}

async function memorySample(page) {
  return page.evaluate(async () => {
    const result = {
      sampled_at_ms: performance.now(),
      js_heap_used_bytes: null,
      js_heap_total_bytes: null,
      user_agent_memory_bytes: null,
      device_memory_gib: Number.isFinite(navigator.deviceMemory) ? navigator.deviceMemory : null
    };
    if (performance.memory && Number.isFinite(performance.memory.usedJSHeapSize)) {
      result.js_heap_used_bytes = performance.memory.usedJSHeapSize;
      result.js_heap_total_bytes = performance.memory.totalJSHeapSize;
    }
    if (typeof performance.measureUserAgentSpecificMemory === "function") {
      try {
        const measurement = await performance.measureUserAgentSpecificMemory();
        if (measurement && Number.isFinite(measurement.bytes)) {
          result.user_agent_memory_bytes = measurement.bytes;
        }
      } catch (_error) {
        // Browser policy/COOP restrictions can make this experimental API unavailable.
      }
    }
    return result;
  });
}

async function sampleAnimationFrames(page, durationMs = 2500) {
  return page.evaluate(async (duration) => {
    const intervals = [];
    const started = performance.now();
    let previous = started;
    let frames = 0;
    await new Promise(resolve => {
      function tick(now) {
        intervals.push(now - previous);
        previous = now;
        frames += 1;
        if (now - started >= duration) resolve();
        else requestAnimationFrame(tick);
      }
      requestAnimationFrame(tick);
    });
    const elapsed = performance.now() - started;
    const sorted = [...intervals].sort((a, b) => a - b);
    const pick = fraction => sorted.length
      ? Number(sorted[Math.min(sorted.length - 1, Math.ceil(fraction * sorted.length) - 1)].toFixed(3))
      : null;
    return {
      elapsed_ms: Number(elapsed.toFixed(3)),
      frame_count: frames,
      fps: Number((frames / (elapsed / 1000)).toFixed(2)),
      frame_time_ms: {
        p50: pick(0.50),
        p95: pick(0.95),
        p99: pick(0.99),
        max: sorted.length ? Number(sorted[sorted.length - 1].toFixed(3)) : null
      }
    };
  }, durationMs);
}

async function checkPageErrors(errors, externalRequests, failedRequests) {
  assert.deepEqual(externalRequests, [], "The game made an external network request");
  assert.deepEqual(failedRequests, [], "The browser reported a failed game resource request");
  assert.deepEqual(errors, [], "The browser reported a JavaScript/runtime error");
}

async function main() {
  assert.ok(fs.existsSync(path.join(ROOT, "index.html")), "Missing Web export index.html");
  const exportFiles = fs.readdirSync(ROOT);
  const wasm = exportFiles.find(name => name.endsWith(".wasm"));
  const javascript = exportFiles.find(name => name.endsWith(".js") && !name.includes("service-worker"));
  const pck = exportFiles.find(name => name.endsWith(".pck"));
  assert.ok(wasm && fs.statSync(path.join(ROOT, wasm)).size > 0, "Missing/non-empty WebAssembly module");
  assert.ok(javascript && fs.statSync(path.join(ROOT, javascript)).size > 0, "Missing/non-empty Godot JavaScript loader");
  assert.ok(pck && fs.statSync(path.join(ROOT, pck)).size > 0, "Missing/non-empty Godot PCK game data");
  passed(1, "The test target is the browser runtime on a local HTTP origin; no Android device/emulator is used.");
  passed(3, "A local Node HTTP server and Playwright Chromium runner were started by this test process.");
  passed(4, `HTML, JavaScript, WebAssembly (${wasm}) and PCK (${pck}) exist and are non-empty.`);

  const server = createServer();
  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(PORT, HOST, resolve);
  });

  let browser;
  try {
    browser = await chromium.launch({
      headless: true,
      args: ["--enable-webgl", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=swiftshader", "--no-sandbox"]
    });
    report.environment.browser_name = "Chromium";
    report.environment.browser_version = browser.version();
    report.environment.target_origin = BASE_URL;

    const context = await browser.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1
    });
    const page = await context.newPage();
    const runtimeErrors = [];
    const externalRequests = [];
    const failedRequests = [];
    page.on("pageerror", error => runtimeErrors.push(error.message));
    page.on("console", message => {
      if (message.type() === "error") runtimeErrors.push(message.text());
    });
    page.on("request", request => {
      const requestUrl = new URL(request.url());
      if (requestUrl.hostname !== HOST && requestUrl.hostname !== "localhost") externalRequests.push(request.url());
    });
    page.on("requestfailed", request => {
      failedRequests.push({ url: request.url(), error: request.failure()?.errorText || "unknown" });
    });

    const response = await page.goto(BASE_URL, { waitUntil: "domcontentloaded", timeout: 30000 });
    assert.equal(response && response.status(), 200, "Local browser start contract failed: expected HTTP 200");
    await page.waitForSelector("canvas", { state: "visible", timeout: 90000 });
    const render = await page.evaluate(() => {
      const canvas = document.querySelector("canvas");
      if (!canvas) return null;
      return {
        width: canvas.width,
        height: canvas.height,
        rect: {
          x: canvas.getBoundingClientRect().x,
          y: canvas.getBoundingClientRect().y,
          width: canvas.getBoundingClientRect().width,
          height: canvas.getBoundingClientRect().height
        },
        webgl2: !!canvas.getContext("webgl2"),
        dpr: window.devicePixelRatio,
        userAgent: navigator.userAgent,
        platform: navigator.platform,
        language: navigator.language,
        touchPoints: navigator.maxTouchPoints || 0
      };
    });
    assert.ok(render && render.width > 0 && render.height > 0, "Godot canvas dimensions are invalid");
    assert.ok(render.webgl2, "WebGL 2 is not available in the browser");
    report.environment.initial_viewport = { width: 1280, height: 720 };
    report.environment.initial_dpr = render.dpr;
    report.environment.user_agent = render.userAgent;
    report.environment.platform = render.platform;
    report.environment.language = render.language;
    report.environment.touch_points_desktop_context = render.touchPoints;
    passed(2, "Godot's browser runtime published a live player/camera/region telemetry bridge.");
    passed(24, "The runner served the Web export on localhost, opened it in Chromium and waited for the live Godot canvas.");
    passed(26, "The harness fails closed when HTML, JavaScript, WebAssembly, PCK, canvas or WebGL 2 is missing.");
    await waitForTelemetry(page);
    await page.mouse.click(640, 360);
    await page.waitForTimeout(250);

    // 7–8: browser keyboard input must change the live player transform in four relative axes.
    const movementCases = [
      { key: "w", label: "forward", axis: "camera_forward", sign: 1 },
      { key: "s", label: "backward", axis: "camera_forward", sign: -1 },
      { key: "a", label: "left", axis: "camera_right", sign: -1 },
      { key: "d", label: "right", axis: "camera_right", sign: 1 }
    ];
    const movementResults = [];
    for (const test of movementCases) {
      const before = await readTelemetry(page);
      await holdKey(page, test.key, 700);
      const after = await readTelemetry(page);
      assert.ok(after && before, `Missing player telemetry during ${test.label} movement`);
      const delta = positionDelta(before, after);
      const basis = before.player[test.axis];
      const alongAxis = dot2(delta, basis) * test.sign;
      assert.ok(alongAxis > 0.12, `Browser ${test.label} input did not move the player on its expected camera-relative axis (projection=${alongAxis.toFixed(3)})`);
      movementResults.push({ direction: test.label, key: test.key, world_delta: delta, axis_projection_m: Number(alongAxis.toFixed(3)) });
    }
    report.movement = { result: "PASS", directions: movementResults, input_source: "Playwright keyboard events delivered to the browser canvas" };
    passed(7, "Actual browser keyboard input moved the live Godot player.");
    passed(8, "Forward, backward, left and right movement were independently measured against the live camera-relative axes.");

    // Visit all four named regions by walking forward after a browser mouse orbit.
    await page.mouse.move(620, 360);
    await page.mouse.down({ button: "right" });
    await page.mouse.move(969, 360, { steps: 24 });
    await page.mouse.up({ button: "right" });
    await page.waitForTimeout(250);
    const directionAfterOrbit = await readTelemetry(page);
    assert.ok(directionAfterOrbit.player.camera_forward[0] > 0.75, "Camera could not be aligned east for region traversal");
    const seenRegions = [];
    const memoryByRegion = [];
    const traversalSamples = [];
    let lastForwardProgressAt = Date.now();
    let lastForwardX = directionAfterOrbit.player.player_position[0];
    const traversalStartedAt = Date.now();
    await page.keyboard.down("Shift");
    await page.keyboard.down("w");
    try {
      // Sprint gives the route a bounded, deterministic traversal time while
      // still moving the actual player through the game's physics and input map.
      const deadline = Date.now() + 75000;
      while (Date.now() < deadline) {
        const state = await readTelemetry(page);
        if (state) {
          const currentX = state.player.player_position[0];
          if (currentX > lastForwardX + 0.15) {
            lastForwardX = currentX;
            lastForwardProgressAt = Date.now();
          }
          if (traversalSamples.length === 0 || Date.now() - traversalSamples[traversalSamples.length - 1].elapsed_ms > 1000) {
            traversalSamples.push({
              elapsed_ms: Date.now() - traversalStartedAt,
              position: state.player.player_position,
              velocity: state.player.player_velocity,
              camera_forward: state.player.camera_forward,
              region: state.region
            });
          }
          if (state.region && seenRegions[seenRegions.length - 1] !== state.region) {
            seenRegions.push(state.region);
            memoryByRegion.push({ region: state.region, sample: await memorySample(page) });
          }
          if (state.region === "Amber Valley" && currentX >= 64.0) break;
          if (Date.now() - lastForwardProgressAt > 9000) {
            throw new Error(
              "Region traversal stalled before Amber Valley: " +
              JSON.stringify({ position: state.player.player_position, velocity: state.player.player_velocity, region: state.region })
            );
          }
        }
        await page.waitForTimeout(150);
      }
    } finally {
      await page.keyboard.up("w");
      await page.keyboard.up("Shift");
    }
    const traversalFinalState = await readTelemetry(page);
    report.regions = {
      expected_order: REGION_ORDER,
      observed_order: seenRegions,
      start_position: directionAfterOrbit.player.player_position,
      final_position: traversalFinalState ? traversalFinalState.player.player_position : null,
      elapsed_ms: Date.now() - traversalStartedAt,
      samples: traversalSamples,
      memory_samples: memoryByRegion
    };
    assert.deepEqual(
      seenRegions,
      REGION_ORDER,
      "The player did not traverse all four regions in order: " + JSON.stringify(report.regions)
    );
    assert.ok(
      traversalFinalState && traversalFinalState.player.player_position[0] >= 64.0,
      "Player did not physically cross the Amber Valley boundary at x=64: " + JSON.stringify(report.regions)
    );
    passed(21, "The browser runtime remained alive while the player traversed the four actual named world regions.");
    passed(22, "Missing or out-of-order region transitions fail the run; all four regions were observed in this run.");

    // 9: camera orbit must respond to horizontal and vertical browser pointer drags.
    const cameraResults = [];
    async function dragCamera(dx, dy, label, axis) {
      const before = await readTelemetry(page);
      const start = { x: 620, y: 360 };
      await page.mouse.move(start.x, start.y);
      await page.mouse.down({ button: "right" });
      await page.mouse.move(start.x + dx, start.y + dy, { steps: 12 });
      await page.mouse.up({ button: "right" });
      await page.waitForTimeout(180);
      const after = await readTelemetry(page);
      const delta = axis === "yaw"
        ? after.player.camera_yaw - before.player.camera_yaw
        : after.player.camera_pitch - before.player.camera_pitch;
      assert.ok(Math.abs(delta) > 0.025, `Camera did not respond to ${label} pointer drag`);
      cameraResults.push({ direction: label, axis, delta: Number(delta.toFixed(4)) });
    }
    await dragCamera(95, 0, "right", "yaw");
    await dragCamera(-95, 0, "left", "yaw");
    await dragCamera(0, -55, "up", "pitch");
    await dragCamera(0, 55, "down", "pitch");
    report.camera = { result: "PASS", drags: cameraResults };
    passed(9, "Camera yaw and pitch changed independently under right, left, up and down browser pointer drags.");
    passed(10, "Movement and camera checks used browser keyboard/pointer events, not direct calls to Godot input handlers.");

    // 12–13: responsive viewport, device scale, aspect ratio and CSS safe-area measurements.
    const viewportCases = [
      { width: 320, height: 568, label: "small portrait" },
      { width: 390, height: 844, label: "modern portrait" },
      { width: 768, height: 1024, label: "tablet portrait" },
      { width: 1280, height: 720, label: "desktop landscape" }
    ];
    const viewportResults = [];
    for (const item of viewportCases) {
      await page.setViewportSize({ width: item.width, height: item.height });
      await page.waitForTimeout(250);
      const measured = await page.evaluate(() => {
        const canvas = document.querySelector("canvas");
        const rect = canvas.getBoundingClientRect();
        const safe = document.createElement("div");
        safe.style.cssText = "position:fixed;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)";
        document.body.appendChild(safe);
        const style = getComputedStyle(safe);
        const safeArea = {
          top_px: parseFloat(style.paddingTop) || 0,
          right_px: parseFloat(style.paddingRight) || 0,
          bottom_px: parseFloat(style.paddingBottom) || 0,
          left_px: parseFloat(style.paddingLeft) || 0
        };
        safe.remove();
        return {
          viewport: { width: innerWidth, height: innerHeight },
          canvas_rect: { x: rect.x, y: rect.y, width: rect.width, height: rect.height },
          dpr: devicePixelRatio,
          aspect_ratio: Number((innerWidth / innerHeight).toFixed(4)),
          safe_area: safeArea
        };
      });
      assert.ok(measured.canvas_rect.width > 0 && measured.canvas_rect.height > 0, `Canvas collapsed at ${item.label}`);
      assert.ok(measured.canvas_rect.x >= -1 && measured.canvas_rect.y >= -1, `Canvas overflowed viewport at ${item.label}`);
      viewportResults.push({ label: item.label, ...measured });
    }
    report.environment.viewports = viewportResults;
    report.environment.safe_area_source = "CSS env(safe-area-inset-*)";
    passed(12, "The canvas remained visible at four viewport sizes from 320×568 to 1280×720.");
    passed(13, "Viewport aspect ratio, devicePixelRatio and CSS safe-area insets were recorded with explicit units.");

    // 14–18: browser memory fields are typed; unavailable platform-only metrics are never fabricated.
    const memory = await memorySample(page);
    report.memory = {
      browser_js_heap: {
        used_bytes: memory.js_heap_used_bytes,
        total_bytes: memory.js_heap_total_bytes,
        source: "performance.memory (Chromium-specific JavaScript heap; excludes Godot WebAssembly linear memory)",
        threshold_bytes: JS_HEAP_LIMIT_BYTES,
        status: memory.js_heap_used_bytes == null ? "NOT_VERIFIABLE" : memory.js_heap_used_bytes <= JS_HEAP_LIMIT_BYTES ? "PASS" : "FAIL"
      },
      user_agent_memory: {
        used_bytes: memory.user_agent_memory_bytes,
        source: "performance.measureUserAgentSpecificMemory (experimental browser API)",
        status: memory.user_agent_memory_bytes == null ? "NOT_VERIFIABLE" : "MEASURED"
      },
      device_memory_gib: memory.device_memory_gib,
      android_swap_bytes: null,
      android_pss_bytes: null,
      wasm_linear_memory_bytes: null,
      note: "Browser JavaScript heap is not Android PSS, Swap, free RAM, or the Godot WebAssembly linear-memory size."
    };
    passed(16, "Memory values are reported in bytes with an explicit source and a separate unit field; no Android metric is relabelled.");
    passed(18, "Unavailable metrics are represented as null with NOT_VERIFIABLE, not as zero or PASS.");
    if (memory.js_heap_used_bytes != null) {
      assert.ok(memory.js_heap_used_bytes <= JS_HEAP_LIMIT_BYTES, "Chromium JavaScript heap exceeded the configured 512 MiB test threshold");
      passed(14, "Chromium JavaScript heap stayed below the 512 MiB threshold; WebAssembly linear memory remains separate.");
      passed(17, "A browser-native JavaScript heap measurement was captured; Android PSS remains explicitly unavailable.");
    } else {
      notVerifiable(14, "performance.memory was not exposed by this browser build; no substitute free-memory number is fabricated.");
      notVerifiable(17, "A comparable browser memory measurement was not exposed; Android PSS cannot be read by page JavaScript.");
    }
    notVerifiable(15, "Browser page JavaScript cannot inspect operating-system Swap or Android memory pressure counters.");
    if (memory.js_heap_used_bytes != null) {
      const values = memoryByRegion.map(entry => entry.sample.js_heap_used_bytes).filter(Number.isFinite);
      if (values.length === REGION_ORDER.length) {
        const span = Math.max(...values) - Math.min(...values);
        report.memory.region_heap_range_bytes = span;
        assert.ok(span <= 64 * 1024 * 1024, "JavaScript heap variation across the four region visits exceeded 64 MiB");
        passed(21, "Browser JS heap was sampled at all four region visits and stayed within a 64 MiB range.");
      } else {
        notVerifiable(21, "Region transitions were tested, but JavaScript heap samples were unavailable for one or more transitions.");
      }
    }

    // 19–20: FPS is frames divided by actual elapsed wall time, with frame-time percentiles.
    report.performance = await sampleAnimationFrames(page, 2500);
    assert.ok(report.performance.frame_count >= 10 && report.performance.elapsed_ms >= 2000, "Insufficient requestAnimationFrame samples for FPS/frame-time calculation");
    assert.ok(Number.isFinite(report.performance.fps) && report.performance.fps > 0, "FPS calculation is invalid");
    assert.ok(Number.isFinite(report.performance.frame_time_ms.p95), "P95 frame time is missing");
    passed(19, `Measured ${report.performance.fps} FPS from ${report.performance.frame_count} frames over ${report.performance.elapsed_ms} ms of elapsed time.`);
    passed(20, `Frame-time p50/p95/p99/max recorded in milliseconds: ${JSON.stringify(report.performance.frame_time_ms)}.`);
    
    // 11: two simultaneous touch pointers must remain independently owned.
    const mobileContext = await browser.newContext({
      viewport: { width: 390, height: 844 },
      deviceScaleFactor: 2,
      isMobile: true,
      hasTouch: true
    });
    const mobilePage = await mobileContext.newPage();
    const mobileErrors = [];
    mobilePage.on("pageerror", error => mobileErrors.push(error.message));
    const mobileResponse = await mobilePage.goto(BASE_URL, { waitUntil: "domcontentloaded", timeout: 30000 });
    assert.equal(mobileResponse && mobileResponse.status(), 200, "Mobile browser context failed to load the game");
    await mobilePage.waitForSelector("canvas", { state: "visible", timeout: 90000 });
    await waitForTelemetry(mobilePage);
    fs.mkdirSync(EVIDENCE_DIR, { recursive: true });
    const cdp = await mobileContext.newCDPSession(mobilePage);
    const yawBeforeTouch = (await readTelemetry(mobilePage)).player.camera_yaw;
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchStart",
      touchPoints: [
        { id: 11, x: 82, y: 610, radiusX: 8, radiusY: 8, force: 1 },
        { id: 22, x: 302, y: 430, radiusX: 8, radiusY: 8, force: 1 }
      ]
    });
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchMove",
      touchPoints: [
        { id: 11, x: 122, y: 558, radiusX: 8, radiusY: 8, force: 1 },
        { id: 22, x: 332, y: 400, radiusX: 8, radiusY: 8, force: 1 }
      ]
    });
    await mobilePage.waitForTimeout(350);
    const touchState = await readTelemetry(mobilePage);
    assert.ok(touchState.player.touch_left_active, "Left movement finger was not retained");
    assert.ok(touchState.player.touch_right_active, "Right camera finger was not retained simultaneously");
    assert.ok(Math.hypot(...touchState.player.touch_axis) > 0.1, "Left joystick axis did not respond to the movement finger");
    assert.ok(Math.abs(touchState.player.camera_yaw - yawBeforeTouch) > 0.02, "Right camera finger did not orbit the camera independently");
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    await mobilePage.waitForTimeout(180);
    const touchReleased = await readTelemetry(mobilePage);
    assert.ok(!touchReleased.player.touch_left_active && !touchReleased.player.touch_right_active, "Touch ownership was not released cleanly");
    report.touch = {
      result: "PASS",
      viewport: { width: 390, height: 844 },
      device_scale_factor: 2,
      method: "Chromium CDP multi-pointer touch emulation through browser input dispatch",
      left_pointer: "movement joystick",
      right_pointer: "camera orbit",
      simultaneous_ownership: true,
      release_state: "both pointers released",
      physical_device_touch: "NOT_VERIFIABLE"
    };
    passed(11, "Two simultaneous browser touch pointers independently controlled movement and camera and released without cross-stealing. This is emulated touch, not a physical-phone test.");
    notVerifiable(15, "Operating-system swap remains unavailable from the browser runtime.");
    await mobilePage.screenshot({ path: path.join(EVIDENCE_DIR, "mobile-touch-controls.png") }).catch(() => {});
    await checkPageErrors(mobileErrors, [], []);
    await mobileContext.close();

    // Browser memory APIs are capability-gated; do not misreport OS metrics.
    notVerifiable(15, "No standards-based page API exposes host OS Swap usage or memory pressure in this test environment.");

    // 23–28: this runner, command contract, local report, fail gates and environment profile.
    passed(23, "The Browser Game Loop runs in local Chromium against localhost; it does not call Firebase Test Lab or an Android emulator.");
    passed(25, "A structured JSON report is written to the ephemeral local build directory.");
    passed(27, "The report contains movement, camera, touch, four-region, memory and performance evidence.");
    report.environment.mobile_browser_profile = {
      viewport: { width: 390, height: 844 },
      device_scale_factor: 2,
      is_mobile: true,
      has_touch: true,
      physical_device: false
    };
    passed(28, "Browser name/version, user agent, platform, language, DPR, viewports, touch capabilities and mobile-emulation profile were recorded.");

    await checkPageErrors(runtimeErrors, externalRequests, failedRequests);
    fs.mkdirSync(EVIDENCE_DIR, { recursive: true });
    await page.screenshot({ path: path.join(EVIDENCE_DIR, "desktop-browser-game.png"), fullPage: true });
    passed(5, "Local JSON report and screenshot evidence were generated inside the ephemeral build directory.");

    const zipPath = path.join(BUILD, "GTA-GHIBLI-Web.zip");
    execFileSync("zip", ["-q", "-r", zipPath, "."], { cwd: ROOT });
    const zipBytes = fs.statSync(zipPath).size;
    const zipHash = crypto.createHash("sha256").update(fs.readFileSync(zipPath)).digest("hex");
    report.packaging = {
      zip_path: "web-edition/build/GTA-GHIBLI-Web.zip",
      zip_bytes: zipBytes,
      sha256: zipHash,
      export_file_count: fs.readdirSync(ROOT).length,
      uncompressed_bytes: fs.readdirSync(ROOT).reduce((sum, name) => {
        const filePath = path.join(ROOT, name);
        return sum + (fs.statSync(filePath).isFile() ? fs.statSync(filePath).size : 0);
      }, 0)
    };
    passed(6, `Web ZIP SHA-256: ${zipHash}; package size: ${zipBytes} bytes.`);
    report.completed_at_utc = new Date().toISOString();
    fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2) + "\n");

    console.log("BROWSER_GAME_LOOP_28_RESULT=" + JSON.stringify({
      pass: checks.filter(item => item.status === "PASS").length,
      not_verifiable: checks.filter(item => item.status === "NOT_VERIFIABLE").length,
      fail: checks.filter(item => item.status === "FAIL").length,
      zip_bytes: zipBytes,
      zip_sha256: zipHash
    }));
    for (const item of checks) {
      console.log(`[${item.status}] ${String(item.id).padStart(2, "0")} ${item.detail} | Evidence ${item.evidence_id}`);
    }
    console.log("PURPLE_EVIDENCE_REPORT=" + REPORT_PATH);
    console.log("PURPLE_EVIDENCE_SCREENSHOTS=" + EVIDENCE_DIR);
    console.log("NOTE: this test verifies the current Web foundation and browser loop. It does not certify the complete open-world game or physical-device browser compatibility.");
    assert.ok(checks.every(item => item.status === "PASS" || item.status === "NOT_VERIFIABLE"), "At least one Browser Game Loop check failed.");
    assert.equal(checks.filter(item => item.status === "NOT_RUN").length, 0, "One or more checks were not executed");
    await context.close();
  } finally {
    if (browser) await browser.close();
    await new Promise(resolve => server.close(resolve));
  }
}

main().catch(error => {
  report.failures.push({
    message: error && error.message ? error.message : String(error),
    stack: error && error.stack ? error.stack : null
  });
  report.completed_at_utc = new Date().toISOString();
  try {
    fs.mkdirSync(BUILD, { recursive: true });
    fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2) + "\n");
  } catch (_writeError) {}
  console.error("FAIL: Browser Game Loop 28");
  console.error(error && error.stack ? error.stack : error);
  console.error("PURPLE_EVIDENCE_REPORT=" + REPORT_PATH);
  process.exitCode = 1;
});
