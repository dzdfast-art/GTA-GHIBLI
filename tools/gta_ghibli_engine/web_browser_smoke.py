#!/usr/bin/env python3
"""Serve and launch the exported GTA-GHIBLI Web build in headless Chromium."""
from __future__ import annotations

import argparse
import base64
import json
import threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import sync_playwright

REQUIRED_ASSETS = {"index.js", "index.wasm", "index.pck"}
VOICE_GUARD_PATH = "scripts/web/voice_fetch_redirect_guard.js"


def capture_screenshot(page, destination: Path) -> dict:
    """Capture and verify a real PNG from Chromium's DevTools protocol."""
    session = page.context.new_cdp_session(page)
    try:
        result = session.send("Page.captureScreenshot", {"format": "png", "captureBeyondViewport": True})
        data = base64.b64decode(result["data"], validate=True)
        if not data.startswith(b"\\x89PNG\\r\\n\\x1a\\n"):
            raise RuntimeError("Chromium returned data without a valid PNG signature")
        if len(data) < 1024:
            raise RuntimeError(f"Chromium screenshot is unexpectedly small ({len(data)} bytes)")
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
        saved = destination.read_bytes()
        if saved != data or not saved.startswith(b"\\x89PNG\\r\\n\\x1a\\n"):
            raise RuntimeError("Saved screenshot failed its read-back integrity check")
        return {"path": str(destination), "size_bytes": len(saved), "format": "png", "verified": True}
    finally:
        session.detach()


def run_smoke_test(web_dir: Path, evidence_dir: Path) -> dict:
    errors: list[str] = []
    responses: dict[str, dict[str, object]] = {}
    page_errors: list[str] = []
    console_errors: list[str] = []
    failed_requests: list[str] = []
    browser_state: dict[str, object] = {}
    screenshot_evidence: dict[str, object] = {"verified": False}
    evidence_dir.mkdir(parents=True, exist_ok=True)

    class WebHandler(SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=str(web_dir), **kwargs)

        def guess_type(self, path):
            if path.lower().endswith(".wasm"):
                return "application/wasm"
            return super().guess_type(path)

        def log_message(self, format, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), WebHandler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    url = f"http://127.0.0.1:{server.server_port}/index.html"
    browser = None
    page = None

    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                headless=True,
                timeout=30000,
                args=[
                    "--no-sandbox",
                    "--disable-dev-shm-usage",
                    "--enable-webgl",
                    "--ignore-gpu-blocklist",
                    "--use-gl=angle",
                    "--use-angle=swiftshader",
                    "--enable-unsafe-swiftshader",
                ],
            )
            page = browser.new_page(viewport={"width": 1280, "height": 720})
            page.set_default_timeout(30000)
            page.on("pageerror", lambda error: page_errors.append(str(error)))
            page.on(
                "console",
                lambda message: console_errors.append(message.text)
                if message.type == "error" else None,
            )
            page.on(
                "requestfailed",
                lambda request: failed_requests.append(
                    f"{request.url}: {request.failure}"
                ),
            )

            def record_response(response):
                response_path = urlparse(response.url).path.lstrip("/")
                name = Path(response_path).name
                if name in REQUIRED_ASSETS:
                    responses[name] = {
                        "status": response.status,
                        "content_type": response.headers.get("content-type", ""),
                    }
                if response_path == VOICE_GUARD_PATH:
                    responses[VOICE_GUARD_PATH] = {
                        "status": response.status,
                        "content_type": response.headers.get("content-type", ""),
                    }

            page.on("response", record_response)
            response = page.goto(
                url, wait_until="domcontentloaded", timeout=45000
            )
            if response is None or response.status != 200:
                errors.append("Web index.html did not return HTTP 200")

            page.wait_for_selector("canvas#canvas", timeout=30000)
            page.wait_for_function(
                """() => {
                    const canvas = document.querySelector("canvas#canvas");
                    return !!canvas && canvas.width > 0 && canvas.height > 0;
                }""",
                timeout=30000,
            )
            page.wait_for_timeout(5000)

            browser_state = page.evaluate(
                """() => {
                    const canvas = document.querySelector("canvas#canvas");
                    return {
                        title: document.title,
                        canvasWidth: canvas ? canvas.width : 0,
                        canvasHeight: canvas ? canvas.height : 0,
                        webgl2: !!(canvas && canvas.getContext("webgl2")),
                        wasmAvailable: typeof WebAssembly === "object",
                        readyState: document.readyState,
                        bodyText: document.body ? document.body.innerText.slice(0, 1000) : ""
                    };
                }"""
            )
            try:
                screenshot_evidence = capture_screenshot(page, evidence_dir / "web-preview.png")
            except Exception as screenshot_exc:
                errors.append(f"Screenshot capture or verification failed: {type(screenshot_exc).__name__}: {screenshot_exc}")

            if browser_state["title"] != "GTA GHIBLI":
                errors.append(f"Unexpected browser title: {browser_state['title']!r}")
            if not browser_state["webgl2"]:
                errors.append("Chromium could not initialize a WebGL 2 context")
            if not browser_state["wasmAvailable"]:
                errors.append("WebAssembly is unavailable in Chromium")
            if page_errors:
                errors.append("JavaScript runtime exceptions were reported")
            # Keep console diagnostics in the report. Runtime page exceptions and
            # failed required assets are the hard-fail signals below.

            missing_assets = sorted(REQUIRED_ASSETS - set(responses))
            if missing_assets:
                errors.append("Required Web assets were not requested: " + ", ".join(missing_assets))
            for name, details in responses.items():
                if details["status"] != 200:
                    errors.append(f"{name} returned HTTP {details['status']}")
            wasm_type = responses.get("index.wasm", {}).get("content_type", "")
            if "application/wasm" not in wasm_type:
                errors.append(f"index.wasm has an incorrect MIME type: {wasm_type!r}")
            guard = responses.get(VOICE_GUARD_PATH)
            if not guard:
                errors.append(f"Web security sidecar was not requested: {VOICE_GUARD_PATH}")
            elif guard["status"] != 200:
                errors.append(f"Web security sidecar returned HTTP {guard['status']}")
            if any(VOICE_GUARD_PATH in item for item in failed_requests):
                errors.append("Web security sidecar request failed")

    except Exception as exc:
        errors.append(f"{type(exc).__name__}: {exc}")
        if page is not None:
            try:
                browser_state = page.evaluate(
                    """() => ({
                        title: document.title,
                        readyState: document.readyState,
                        canvasPresent: !!document.querySelector("canvas#canvas"),
                        bodyText: document.body ? document.body.innerText.slice(0, 1000) : ""
                    })"""
                )
                screenshot_evidence = capture_screenshot(page, evidence_dir / "web-preview-failure.png")
            except Exception as diagnostic_exc:
                errors.append(f"Failure diagnostics unavailable: {diagnostic_exc}")
    finally:
        # The sync_playwright context manager owns browser shutdown. Closing a
        # browser after that context exits triggers an event-loop-closed error.
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)

    report = {
        "status": "FAIL" if errors else "PASS",
        "url": url,
        "browser": "Chromium (headless)",
        "browser_state": browser_state,
        "screenshot": screenshot_evidence,
        "asset_responses": responses,
        "javascript_errors": page_errors,
        "console_errors": console_errors,
        "failed_requests": failed_requests,
        "errors": errors,
    }
    rendered = json.dumps(report, ensure_ascii=False, indent=2)
    (evidence_dir / "web-browser-smoke.json").write_text(rendered + "\n", encoding="utf-8")
    print(rendered)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--web-dir", type=Path, required=True)
    parser.add_argument("--evidence-dir", type=Path, required=True)
    args = parser.parse_args()
    report = run_smoke_test(args.web_dir, args.evidence_dir)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
