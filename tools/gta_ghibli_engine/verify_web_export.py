#!/usr/bin/env python3
"""Verify the identity and integrity of a Godot 4 Web export."""
from __future__ import annotations

import argparse
import hashlib
import html
import json
import re
from pathlib import Path

REQUIRED_FILES = ("index.html", "index.js", "index.wasm", "index.pck")
EXPECTED_TITLE = "GTA GHIBLI"


def verify_web_export(web_dir: Path) -> dict:
    errors: list[str] = []
    files: dict[str, dict[str, object]] = {}

    for name in REQUIRED_FILES:
        path = web_dir / name
        if not path.is_file() or path.stat().st_size == 0:
            errors.append(f"Missing or empty required Web export file: {name}")
            continue
        data = path.read_bytes()
        files[name] = {
            "size_bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
        }

    index_path = web_dir / "index.html"
    if index_path.is_file():
        source = index_path.read_text(encoding="utf-8", errors="replace")
        title_match = re.search(r"<title\\b[^>]*>(.*?)</title\\s*>", source, re.I | re.S)
        title = html.unescape(title_match.group(1).strip()) if title_match else ""
        if title != EXPECTED_TITLE:
            errors.append(f"Unexpected Web title: {title!r}; expected {EXPECTED_TITLE!r}")
        if not re.search(r"<canvas\\b[^>]*\\bid=[\\\"']canvas[\\\"']", source, re.I):
            errors.append("Godot Web canvas with id='canvas' was not found in index.html")
        if not re.search(r"<script\\b[^>]*\\bsrc=[\\\"'][^\\\"']*index\\.js", source, re.I):
            errors.append("Godot Web loader index.js is not referenced by index.html")

    wasm_path = web_dir / "index.wasm"
    if wasm_path.is_file() and wasm_path.stat().st_size:
        if wasm_path.read_bytes()[:8] != b"\\x00asm\\x01\\x00\\x00\\x00":
            errors.append("index.wasm does not have the valid WebAssembly binary header")

    pck_path = web_dir / "index.pck"
    if pck_path.is_file() and pck_path.stat().st_size:
        if pck_path.read_bytes()[:4] != b"GDPC":
            errors.append("index.pck does not have the expected Godot PCK signature (GDPC)")

    return {
        "status": "FAIL" if errors else "PASS",
        "identity": {"expected_title": EXPECTED_TITLE},
        "required_files": list(REQUIRED_FILES),
        "files": files,
        "errors": errors,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--web-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    report = verify_web_export(args.web_dir)
    rendered = json.dumps(report, ensure_ascii=False, indent=2)
    print(rendered)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered + "\\n", encoding="utf-8")
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
