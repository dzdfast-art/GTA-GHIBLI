#!/usr/bin/env python3
"""Validate that every Wavefront OBJ material-library reference exists."""

from __future__ import annotations

import shlex
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def material_paths(obj_path: Path):
    with obj_path.open("r", encoding="utf-8", errors="replace") as source:
        for line_number, line in enumerate(source, start=1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            if stripped.lower().startswith("mtllib "):
                value = stripped[7:].strip()
                try:
                    libraries = shlex.split(value)
                except ValueError as exc:
                    raise RuntimeError(
                        f"{obj_path.relative_to(ROOT)}:{line_number}: invalid mtllib declaration: {exc}"
                    ) from exc
                for library in libraries:
                    yield line_number, library


def main() -> int:
    obj_files = sorted((ROOT / "assets").rglob("*.obj"))
    missing: list[str] = []
    references = 0

    for obj_path in obj_files:
        for line_number, library in material_paths(obj_path):
            references += 1
            normalized = library.replace("\\", "/")
            if normalized.startswith("res://"):
                material_path = ROOT / normalized[6:]
            else:
                material_path = obj_path.parent / normalized
            if not material_path.is_file():
                missing.append(
                    f"{obj_path.relative_to(ROOT)}:{line_number} -> {library}"
                )

    if missing:
        print("Missing OBJ material libraries:", file=sys.stderr)
        for item in missing:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print(
        f"PASS: checked {len(obj_files)} OBJ files and {references} material-library references; all files exist."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
