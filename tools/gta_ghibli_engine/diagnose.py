#!/usr/bin/env python3
"""Deterministic, offline diagnostics for GTA-GHIBLI CI evidence."""
from __future__ import annotations
import argparse
import json
import re
from pathlib import Path

FATAL_PATTERNS = {
    "android_fatal_exception": re.compile(r"FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT", re.I),
    "process_died": re.compile(r"Process .+ has died|Process .+ (?:crashed|killed)", re.I),
    "godot_script_error": re.compile(r"SCRIPT ERROR:", re.I),
    "shader_compile_failure": re.compile(
        r"SceneShaderGLES3: Program linking failed|Fragment shader active uniforms exceed|shader failed to compile", re.I
    ),
}
NON_FATAL_PATTERNS = {
    "hwui_egl_success_warning": re.compile(
        r"Failed to initialize 101010-2 format,?\s*error\s*=\s*EGL_SUCCESS", re.I
    ),
    "firebase_missing_default_options": re.compile(
        r"Default FirebaseApp failed to initialize because no default options were found", re.I
    ),
}

def classify_log(text: str) -> dict:
    fatal, non_fatal = [], []
    for name, pattern in FATAL_PATTERNS.items():
        matches = [line.strip() for line in text.splitlines() if pattern.search(line)]
        if matches:
            fatal.append({"code": name, "matches": matches[:20]})
    for name, pattern in NON_FATAL_PATTERNS.items():
        matches = [line.strip() for line in text.splitlines() if pattern.search(line)]
        if matches:
            non_fatal.append({"code": name, "matches": matches[:20]})
    return {
        "status": "FAIL" if fatal else "PASS",
        "fatal_findings": fatal,
        "non_fatal_findings": non_fatal,
        "policy": "Only explicit crash, script, process-death, or shader-failure signatures fail this gate.",
    }

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if not args.log.is_file():
        parser.error(f"log file does not exist: {args.log}")
    report = classify_log(args.log.read_text(encoding="utf-8", errors="replace"))
    rendered = json.dumps(report, ensure_ascii=False, indent=2)
    print(rendered)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered + "\n", encoding="utf-8")
    return 1 if report["status"] == "FAIL" else 0

if __name__ == "__main__":
    raise SystemExit(main())
