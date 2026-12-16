#!/usr/bin/env python3
"""Serve and launch the exported GTA-GHIBLI Web build in headless Chromium."""
from __future__ import annotations

import argparse
import json
import threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import sync_playwright


REQUIRED_ASSETS = {"index.js", "index.wasm", "index.pck"}


def run_smoke_test(web_dir: Path, evidence_dir: Path) -> dict:
    errors: list[str] = []
    responses: dict[str, dict[str, object]] = {}
    page_errors: list[str] = []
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

    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                headless=True,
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
            page.on("pageerror", lambda error: page_errors.append(str(error)))

            def record_response(response):
                name = Path(urlparse(response.url).path).name
                if name in REQUIRED_ASSETS:
                    responses[name] = {
                        "status": response.status,
                        "content_type": response.headers.get("content-type", ""),
                    }

            page.on("response", record_response)
            response = page.goto(url, wait_until="domcontentloaded", timeout=90000)
            if response is None or response.status != 200:
                errors.append("Web index.html did not return HTTP 200")

            page.wait_for_selector("canvas#canvas", timeout=90000)
            page.wait_for_function(
                """() => {
                    const canvas = document.querySelector("canvas#canvas");
                    return !!canvas && canvas.width > 0 && canvas.height > 0;
                }""",
                timeout=90000,
            )
            page.wait_for_timeout(12000)

            browser_state = page.evaluate(
                """() => {
                    const canvas = document.querySelector("canvas#canvas");
                    return {
                        title: document.title,
                        canvasWidth: canvas ? canvas.width : 0,
                        canvasHeight: canvas ? canvas.height : 0,
                        webgl2: !!(canvas && canvas.getContext("webgl2")),
                        wasmAvailable: typeof WebAssembly === "object"
                    };
                }"""
            )
            page.screenshot(path=str(evidence_dir / "web-preview.png"), full_page=True)
            browser.close()

            if browser_state["title"] != "GTA GHIBLI":
                errors.append(f"Unexpected browser title: {browser_state['title']!r}")
            if not browser_state["webgl2"]:
                errors.append("Chromium could not initialize a WebGL 2 context")
            if not browser_state["wasmAvailable"]:
                errors.append("WebAssembly is unavailable in Chromium")
            if page_errors:
                errors.append("JavaScript runtime exceptions were reported")

            missing_assets = sorted(REQUIRED_ASSETS - set(responses))
            if missing_assets:
                errors.append("Required Web assets were not requested: " + ", ".join(missing_assets))
            for name, details in responses.items():
                if details["status"] != 200:
                    errors.append(f"{name} returned HTTP {details['status']}")
            wasm_type = responses.get("index.wasm", {}).get("content_type", "")
            if "application/wasm" not in wasm_type:
                errors.append(f"index.wasm has an incorrect MIME type: {wasm_type!r}")

            report = {
                "status": "FAIL" if errors else "PASS",
                "url": url,
                "browser": "Chromium (headless)",
                "browser_state": browser_state,
                "asset_responses": responses,
                "javascript_errors": page_errors,
                "errors": errors,
            }
    except Exception as exc:
        report = {
            "status": "FAIL",
            "url": url,
            "browser": "Chromium (headless)",
            "asset_responses": responses,
            "javascript_errors": page_errors,
            "errors": errors + [f"{type(exc).__name__}: {exc}"],
        }
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)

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
