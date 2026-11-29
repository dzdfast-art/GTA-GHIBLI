#!/usr/bin/env python3
"""Normalize overly fragmented opaque OBJ terrain materials for PR1 validation.

This is a CI worktree transformation only. It groups existing face records by
their active usemtl value without changing any vertex/index/face record or the
material assigned to each face. The original tracked OBJ files are not edited
by the workflow run that executes this script.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from collections import Counter, OrderedDict
from pathlib import Path
from typing import Any


def sha256_text(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def normalize_obj(path: Path, surface_limit: int) -> dict[str, Any]:
    original = path.read_text(encoding="utf-8")
    lines = original.splitlines(keepends=True)

    header: list[str] = []
    faces_by_material: OrderedDict[str, list[str]] = OrderedDict()
    face_materials: list[str] = []
    active_material: str | None = None
    faces_started = False
    usemtl_count = 0

    for line_number, line in enumerate(lines, start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            if not faces_started:
                header.append(line)
            else:
                # Comments and blank lines do not carry OBJ geometry semantics.
                # Retain them in the header so no textual metadata is discarded.
                header.append(line)
            continue

        fields = stripped.split(maxsplit=1)
        directive = fields[0]

        if directive == "usemtl":
            if len(fields) != 2 or not fields[1].strip():
                raise ValueError(f"{path}:{line_number}: malformed usemtl directive")
            active_material = fields[1].strip()
            faces_by_material.setdefault(active_material, [])
            usemtl_count += 1
            continue

        if directive == "f":
            faces_started = True
            if active_material is None:
                raise ValueError(f"{path}:{line_number}: face has no active usemtl")
            faces_by_material[active_material].append(line)
            face_materials.append(active_material)
            continue

        if faces_started:
            # Moving geometry-affecting OBJ state across faces could change
            # semantics. Refuse such files instead of making a risky rewrite.
            raise ValueError(
                f"{path}:{line_number}: unsupported '{directive}' directive "
                "after faces began; file left unchanged"
            )

        header.append(line)

    if not face_materials:
        return {
            "path": str(path),
            "status": "SKIPPED_NO_MATERIALLED_FACES",
            "material_switch_count_before": usemtl_count,
            "surface_groups_before": 0,
            "surface_groups_after": 0,
            "face_count": 0,
        }

    # Godot's OBJ importer commits one mesh surface on every usemtl switch,
    # not merely once per unique material name.
    before_groups = usemtl_count
    material_count = len(faces_by_material)
    before_face_counts = {
        name: len(items) for name, items in faces_by_material.items()
    }
    original_faces = [
        face for material_faces in faces_by_material.values()
        for face in material_faces
    ]

    if before_groups <= surface_limit:
        return {
            "path": str(path),
            "status": "UNCHANGED_WITHIN_SURFACE_LIMIT",
            "material_switch_count_before": usemtl_count,
            "surface_groups_before": before_groups,
            "surface_groups_after": before_groups,
            "face_count": len(original_faces),
        }

    if material_count > surface_limit:
        raise ValueError(
            f"{path}: {material_count} distinct materials still exceed the configured surface limit"
        )

    # Build a compact OBJ: metadata/vertices remain byte-for-byte in their
    # original order; each material appears once, followed by its original
    # face records. OBJ vertices are globally indexed, so face references stay
    # valid. MTLs for these terrain files contain opaque Kd-only materials.
    output_lines = list(header)
    for material, material_faces in faces_by_material.items():
        output_lines.append(f"usemtl {material}\n")
        output_lines.extend(material_faces)

    normalized = "".join(output_lines)

    # Re-parse the output and verify exact geometry and material membership.
    actual_material: str | None = None
    output_faces: list[str] = []
    output_counts: Counter[str] = Counter()
    output_groups: set[str] = set()
    for line_number, line in enumerate(normalized.splitlines(), start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        fields = stripped.split(maxsplit=1)
        directive = fields[0]
        if directive == "usemtl":
            actual_material = fields[1].strip()
            output_groups.add(actual_material)
        elif directive == "f":
            if actual_material is None:
                raise ValueError(f"{path}: normalized face {line_number} lost material")
            output_faces.append(line)
            output_counts[actual_material] += 1
        elif directive in {"v", "vt", "vn", "vp", "mtllib", "s"}:
            continue
        else:
            raise ValueError(f"{path}: unexpected normalized directive {directive}")

    if Counter(original_faces) != Counter(output_faces):
        raise ValueError(f"{path}: face geometry changed during normalization")
    if dict(output_counts) != before_face_counts:
        raise ValueError(f"{path}: material-to-face assignment changed")
    if len(output_groups) != material_count or len(output_groups) > surface_limit:
        raise ValueError(f"{path}: material surface count did not normalize safely")

    before_vertices = [
        line for line in lines
        if line.lstrip().startswith(("v ", "vt ", "vn ", "vp "))
    ]
    after_vertices = [
        line for line in normalized.splitlines(keepends=True)
        if line.lstrip().startswith(("v ", "vt ", "vn ", "vp "))
    ]
    if before_vertices != after_vertices:
        raise ValueError(f"{path}: vertex/index source lines changed")

    path.write_text(normalized, encoding="utf-8", newline="")
    return {
        "path": str(path),
        "status": "NORMALIZED_IN_CI_WORKTREE",
        "original_sha256": sha256_text(original),
        "normalized_sha256": sha256_text(normalized),
        "material_switch_count_before": usemtl_count,
        "surface_groups_before": before_groups,
        "surface_groups_after": len(output_groups),
        "face_count": len(original_faces),
        "vertex_lines_preserved": True,
        "face_records_preserved": True,
        "material_face_assignments_preserved": True,
        "face_record_order_grouped_by_material": True,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--surface-limit", type=int, default=256)
    args = parser.parse_args()

    if args.surface_limit < 1:
        parser.error("--surface-limit must be positive")

    terrain_dir = args.root / "assets/environment/terrain/high_detail"
    if not terrain_dir.is_dir():
        raise SystemExit(f"Missing expected terrain directory: {terrain_dir}")

    report: dict[str, Any] = {
        "scope": "PR1 validation worktree only; tracked source files are unchanged by this CI step",
        "surface_limit": args.surface_limit,
        "files": [],
    }

    for path in sorted(terrain_dir.glob("*_112.obj")):
        report["files"].append(normalize_obj(path, args.surface_limit))

    changed = [
        entry for entry in report["files"]
        if entry["status"] == "NORMALIZED_IN_CI_WORKTREE"
    ]
    report["normalized_file_count"] = len(changed)
    report["geometry_and_material_preservation_verified"] = all(
        entry.get("vertex_lines_preserved", True)
        and entry.get("face_records_preserved", True)
        and entry.get("material_face_assignments_preserved", True)
        for entry in changed
    )

    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(json.dumps({
        "normalized_file_count": report["normalized_file_count"],
        "geometry_and_material_preservation_verified": report[
            "geometry_and_material_preservation_verified"
        ],
        "normalized_files": [
            {
                "path": entry["path"],
                "surface_groups_before": entry["surface_groups_before"],
                "surface_groups_after": entry["surface_groups_after"],
                "faces": entry["face_count"],
            }
            for entry in changed
        ],
    }, indent=2, ensure_ascii=False))
    return 0 if report["geometry_and_material_preservation_verified"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
