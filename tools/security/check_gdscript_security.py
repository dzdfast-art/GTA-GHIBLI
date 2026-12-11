#!/usr/bin/env python3
"""Repository-specific defensive checks for the GTA GHIBLI GDScript surface.

This is a narrow static guard, not a substitute for a manual security review or
for Godot's own parser. It rejects high-risk APIs and enforces the approved
HTTP voice-download boundary while reporting dynamic loads and file writes for
human review.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXCLUDED_DIRS = {".git", ".godot", "build", ".venv", "node_modules"}
HTTP_ALLOWLIST = {
    "scripts/characters/mira_npc.gd",
    "scripts/characters/world_npc_actor.gd",
}
FORBIDDEN = {
    "OS.execute": re.compile(r"\bOS\s*\.\s*execute\s*\("),
    "OS.create_process": re.compile(r"\bOS\s*\.\s*create_process\s*\("),
    "JavaScriptBridge.eval": re.compile(r"\bJavaScriptBridge\s*\.\s*eval\s*\("),
}
HTTP_PATTERN = re.compile(r"\bHTTPRequest\b")
DYNAMIC_LOAD = re.compile(r"(?<!pre)\bload\s*\(|\bResourceLoader\s*\.\s*load\s*\(")
FILE_WRITE = re.compile(r"\bFileAccess\s*\.\s*open\s*\([^\n]*FileAccess\s*\.\s*(?:WRITE|READ_WRITE)")


def source_files() -> list[Path]:
    files: list[Path] = []
    for path in ROOT.rglob("*.gd"):
        relative = path.relative_to(ROOT)
        if any(part in EXCLUDED_DIRS for part in relative.parts):
            continue
        if path.is_file():
            files.append(path)
    return sorted(files)


def scan(files: list[Path]) -> dict[str, object]:
    failures: list[dict[str, object]] = []
    http_files: list[str] = []
    dynamic_loads: list[str] = []
    file_writes: list[str] = []

    for path in files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        for label, pattern in FORBIDDEN.items():
            for match in pattern.finditer(text):
                line = text.count("\n", 0, match.start()) + 1
                failures.append({"file": rel, "line": line, "rule": label})
        if HTTP_PATTERN.search(text):
            http_files.append(rel)
            if rel not in HTTP_ALLOWLIST:
                failures.append({"file": rel, "line": 1, "rule": "unreviewed HTTPRequest usage"})
            else:
                required = [
                    "VOICE_URL_VALIDATOR",
                    "_is_approved_voice_url",
                    "max_redirects = 0",
                    "body_size_limit",
                ]
                missing = [item for item in required if item not in text]
                if missing:
                    failures.append({
                        "file": rel, "line": 1,
                        "rule": "approved voice boundary incomplete: " + ", ".join(missing),
                    })
        if DYNAMIC_LOAD.search(text):
            dynamic_loads.append(rel)
        if FILE_WRITE.search(text):
            file_writes.append(rel)

    return {
        "gdscript_files_scanned": len(files),
        "http_request_files": http_files,
        "dynamic_load_files_for_review": dynamic_loads,
        "file_write_files_for_review": file_writes,
        "failures": failures,
    }


def self_test() -> None:
    tests = [
        ("OS.execute", "OS.execute('echo', ['x'])"),
        ("OS.create_process", "OS.create_process('x', ['y'])"),
        ("JavaScriptBridge.eval", "JavaScriptBridge.eval('x')"),
    ]
    for label, sample in tests:
        if not FORBIDDEN[label].search(sample):
            raise SystemExit(f"Static scanner self-test failed for {label}")
    if any(pattern.search("var safe := preload('res://safe.gd')") for pattern in FORBIDDEN.values()):
        raise SystemExit("Static scanner self-test rejected a safe preload")
    print("GDSCRIPT_SECURITY_SCANNER_SELF_TEST=PASS")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0

    report = scan(source_files())
    print("GDSCRIPT_SECURITY_AUDIT=" + json.dumps(report, ensure_ascii=False, sort_keys=True))
    if report["failures"]:
        return 1
    print("GDSCRIPT_SECURITY_AUDIT=PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
