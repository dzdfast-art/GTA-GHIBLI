#!/usr/bin/env python3
"""Fail CI when an OBJ exceeds Godot ResourceImporterOBJ's single-mesh surface cap."""

from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
MAX_MESH_SURFACES = 256


def max_surfaces_per_mesh(path: Path) -> int:
    # ResourceImporterOBJ::import() calls _parse_obj(..., p_single_mesh=true).
    # In that mode both 'usemtl' and 'o' commit a surface; 'o' does NOT reset
    # the mesh surface count. Only a face-bearing chunk creates a surface.
    surface_count = 0
    maximum = 0
    has_faces = False

    with path.open("r", encoding="utf-8", errors="replace") as source:
        for raw_line in source:
            line = raw_line.strip()
            if line.startswith("f "):
                has_faces = True
                continue

            if line.startswith("usemtl ") or line.startswith("o "):
                if has_faces:
                    surface_count += 1
                    maximum = max(maximum, surface_count)
                    has_faces = False

    if has_faces:
        surface_count += 1
        maximum = max(maximum, surface_count)

    return maximum


def main() -> int:
    obj_files = sorted(
        path for path in (ROOT / "assets").rglob("*.obj")
        if path.is_file()
    )
    if not obj_files:
        print("FAIL: no OBJ assets were found under assets/.")
        return 1

    offenders = []
    measurements = []
    for path in obj_files:
        surfaces = max_surfaces_per_mesh(path)
        measurements.append((path, surfaces))
        if surfaces > MAX_MESH_SURFACES:
            offenders.append((path, surfaces))

    if offenders:
        print(f"FAIL: {len(offenders)} OBJ assets exceed Godot's {MAX_MESH_SURFACES}-surface-per-mesh limit:")
        for path, surfaces in offenders:
            print(f"  {path.relative_to(ROOT)}: {surfaces} surfaces")
        return 1

    highest_path, highest_count = max(measurements, key=lambda item: item[1])
    print(
        f"PASS: checked {len(measurements)} OBJ assets using Godot's single-mesh import rules; "
        f"maximum is {highest_count}/{MAX_MESH_SURFACES} surfaces in "
        f"{highest_path.relative_to(ROOT)}."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
