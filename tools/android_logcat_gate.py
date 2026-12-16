#!/usr/bin/env python3
"""Strict, evidence-preserving Android/Godot Logcat classifier.

Only one known non-fatal emulator diagnostic is suppressed:
HWUI: Failed to initialize 101010-2 format, error = EGL_SUCCESS.
All crash, Godot script/parser, ANR, process-death, shader, and hard EGL failures
remain fatal.
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any


def _known_hwui_egl_success(line: str) -> bool:
    return (
        "HWUI" in line.upper()
        and "Failed to initialize 101010-2 format" in line
        and "EGL_SUCCESS" in line
    )


def classify_log(text: str, package: str = "org.gtaghibli.game") -> dict[str, Any]:
    package_re = re.escape(package)
    fatal_patterns: list[tuple[str, re.Pattern[str]]] = [
        ("android_fatal_exception", re.compile(r"\\bFATAL EXCEPTION\\b", re.IGNORECASE)),
        ("android_fatal_signal", re.compile(r"\\bFatal signal\\b|\\bSIGSEGV\\b|\\bSIGABRT\\b", re.IGNORECASE)),
        ("application_not_responding", re.compile(rf"\\bANR in\\s+{package_re}\\b", re.IGNORECASE)),
        ("android_process_died", re.compile(rf"\\bProcess\\s+{package_re}\\b.*\\bhas died\\b", re.IGNORECASE)),
        ("godot_script_error", re.compile(r"\\bSCRIPT ERROR:", re.IGNORECASE)),
        ("godot_parser_error", re.compile(r"\\bParser Error:", re.IGNORECASE)),
        ("godot_startup_failure", re.compile(r"Unable to instantiate|Unable to create DisplayServer", re.IGNORECASE)),
        ("shader_failure", re.compile(r"SceneShaderGLES3: Program linking failed|\\bshader\\b.*\\b(?:failed|failure|error)\\b", re.IGNORECASE)),
        ("egl_hard_failure", re.compile(r"\\bEGL_BAD_(?:ALLOC|MATCH|CONTEXT|DISPLAY|SURFACE)\\b|\\bGL_OUT_OF_MEMORY\\b", re.IGNORECASE)),
    ]

    fatal_matches: list[dict[str, str]] = []
    ignored_hwui: list[str] = []
    seen: set[tuple[str, str]] = set()

    for line in text.splitlines():
        # Check fatal signatures first. The HWUI exception can never hide a crash.
        for category, pattern in fatal_patterns:
            if pattern.search(line):
                key = (category, line)
                if key not in seen:
                    fatal_matches.append({"category": category, "line": line})
                    seen.add(key)

        if not any(pattern.search(line) for _, pattern in fatal_patterns):
            if _known_hwui_egl_success(line):
                ignored_hwui.append(line)

    return {
        "status": "FAIL" if fatal_matches else "PASS",
        "package": package,
        "fatal_matches": fatal_matches,
        "ignored_nonfatal_hwui_egl_success_count": len(ignored_hwui),
        "ignored_nonfatal_hwui_egl_success_lines": ignored_hwui,
        "policy": "Only the exact HWUI 101010-2 EGL_SUCCESS diagnostic is non-fatal.",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, help="Path to a plain-text adb logcat capture.")
    parser.add_argument("--package", default="org.gtaghibli.game", help="Android application package.")
    parser.add_argument("--output", help="Optional JSON report output path.")
    args = parser.parse_args()

    report = classify_log(Path(args.input).read_text(encoding="utf-8", errors="replace"), args.package)
    rendered = json.dumps(report, indent=2, ensure_ascii=False)
    if args.output:
        Path(args.output).write_text(rendered + "\n", encoding="utf-8")
    print(rendered)
    return 1 if report["status"] == "FAIL" else 0


if __name__ == "__main__":
    raise SystemExit(main())
