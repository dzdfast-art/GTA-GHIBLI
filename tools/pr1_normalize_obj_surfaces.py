#!/usr/bin/env python3
"""Reduce excessive Wavefront OBJ surface boundaries for PR1 Android CI.

Godot's ResourceImporterOBJ Mesh import path (p_single_mesh=true) commits a
surface whenever it sees usemtl or o. This tool batches original face records
by their existing material. It removes only o boundaries from the OBJ Mesh
import input, where objects are not emitted as separate nodes by this path.
It refuses files with group/smoothing/other state changes after faces begin,
and refuses non-opaque or unresolved material libraries.

This is intended for the verification build worktree. A CI run never changes
the tracked repository's source OBJ files.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from collections import Counter, OrderedDict
from pathlib import Path
from typing import Any


def digest(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def parse_mtl_files(obj_path: Path, header: list[str]) -> tuple[bool, set[str], str]:
    libraries: list[str] = []
    for line in header:
        if line.strip().startswith("mtllib "):
            libraries.extend(line.strip().split()[1:])

    if not libraries:
        return False, set(), "no material library declared"

    known_materials: set[str] = set()
    for library in libraries:
        mtl_path = obj_path.parent / library
        if not mtl_path.is_file():
            return False, known_materials, f"missing material library: {library}"
        text = mtl_path.read_text(encoding="utf-8")
        if any(re.match(r"^\s*(?:d|Tr|map_d)\s+", line) for line in text.splitlines()):
            return False, known_materials, f"non-opaque material directives in {library}"
        known_materials.update(
            line.strip().split(maxsplit=1)[1]
            for line in text.splitlines()
            if line.strip().startswith("newmtl ")
        )
    return True, known_materials, ""


def count_godot_mesh_surfaces(lines: list[str]) -> int:
    """Mirror OBJ importer flush behavior for its single-Mesh import path."""
    pending_faces = 0
    surfaces = 0
    for line in lines:
        fields = line.strip().split(maxsplit=1)
        if not fields:
            continue
        directive = fields[0]
        if directive in {"usemtl", "o"}:
            if pending_faces:
                surfaces += 1
                pending_faces = 0
        elif directive == "f":
            pending_faces += 1
    if pending_faces:
        surfaces += 1
    return surfaces


def normalize_obj(path: Path, surface_limit: int) -> dict[str, Any]:
    original = path.read_text(encoding="utf-8")
    lines = original.splitlines(keepends=True)

    header: list[str] = []
    faces_by_material: OrderedDict[str | None, list[str]] = OrderedDict()
    before_face_materials: list[str | None] = []
    active_material: str | None = None
    faces_started = False
    usemtl_count = 0
    object_count = 0
    group_count = 0

    for line_number, line in enumerate(lines, start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            header.append(line)
            continue

        fields = stripped.split(maxsplit=1)
        directive = fields[0]

        if directive == "g":
            group_count += 1
            return {
                "path": str(path),
                "status": "SKIPPED_GROUP_DIRECTIVES",
                "reason": "OBJ group names can affect imported surface names",
                "usemtl_count": usemtl_count,
                "object_count": object_count,
                "group_count": group_count,
            }

        if directive == "usemtl":
            if len(fields) != 2 or not fields[1].strip():
                return {
                    "path": str(path), "status": "SKIPPED_MALFORMED_USEMTL",
                    "reason": f"malformed usemtl at line {line_number}",
                }
            active_material = fields[1].strip()
            faces_by_material.setdefault(active_material, [])
            usemtl_count += 1
            continue

        if directive == "o":
            object_count += 1
            # In Godot's default OBJ-as-Mesh import path, object directives
            # flush a surface but do not create separate imported scene nodes.
            continue

        if directive == "f":
            faces_started = True
            faces_by_material.setdefault(active_material, []).append(line)
            before_face_materials.append(active_material)
            continue

        if faces_started:
            return {
                "path": str(path),
                "status": "SKIPPED_UNSUPPORTED_STATE_CHANGE",
                "reason": f"directive '{directive}' after faces began at line {line_number}",
                "usemtl_count": usemtl_count,
                "object_count": object_count,
            }
        header.append(line)

    if not before_face_materials:
        return {
            "path": str(path), "status": "SKIPPED_NO_FACES",
            "usemtl_count": usemtl_count, "object_count": object_count,
        }

    surfaces_before = count_godot_mesh_surfaces(lines)
    material_count = len(faces_by_material)
    if surfaces_before <= surface_limit:
        return {
            "path": str(path),
            "status": "UNCHANGED_WITHIN_SURFACE_LIMIT",
            "surface_count_before": surfaces_before,
            "surface_count_after": surfaces_before,
            "material_count": material_count,
            "face_count": len(before_face_materials),
            "object_count": object_count,
        }

    opaque, known_materials, mtl_reason = parse_mtl_files(path, header)
    if not opaque:
        return {
            "path": str(path), "status": "SKIPPED_MATERIAL_SAFETY_CHECK",
            "reason": mtl_reason,
            "surface_count_before": surfaces_before,
            "material_count": material_count,
            "object_count": object_count,
        }

    unresolved = sorted(
        material for material in faces_by_material
        if material is not None and material not in known_materials
    )
    if unresolved:
        return {
            "path": str(path), "status": "SKIPPED_UNRESOLVED_MATERIALS",
            "reason": "material names missing from MTL: " + ", ".join(unresolved),
            "surface_count_before": surfaces_before,
            "material_count": material_count,
            "object_count": object_count,
        }

    if material_count > surface_limit:
        return {
            "path": str(path), "status": "SKIPPED_TOO_MANY_UNIQUE_MATERIALS",
            "surface_count_before": surfaces_before,
            "material_count": material_count,
            "object_count": object_count,
        }

    # Keep all vertex/index/material-library/smoothing source lines untouched.
    # Reorder only face records into a single run per opaque material.
    output_lines = list(header)
    for material, material_faces in faces_by_material.items():
        if material is not None:
            output_lines.append(f"usemtl {material}\n")
        output_lines.extend(material_faces)
    normalized = "".join(output_lines)

    output_faces_by_material: OrderedDict[str | None, list[str]] = OrderedDict()
    actual_material: str | None = None
    output_face_count = 0
    for line_number, line in enumerate(normalized.splitlines(), start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        fields = stripped.split(maxsplit=1)
        directive = fields[0]
        if directive == "usemtl":
            actual_material = fields[1].strip()
        elif directive == "f":
            output_faces_by_material.setdefault(actual_material, []).append(line + "\n" if not line.endswith("\n") else line)
            output_face_count += 1
        elif directive in {"v", "vt", "vn", "vp", "mtllib", "s"}:
            continue
        else:
            raise ValueError(f"{path}: unexpected directive {directive} in normalized output")

    before_faces = Counter(
        (material, face.rstrip("\r\n"))
        for material, material_faces in faces_by_material.items()
        for face in material_faces
    )
    after_faces = Counter(
        (material, face.rstrip("\r\n"))
        for material, material_faces in output_faces_by_material.items()
        for face in material_faces
    )
    if before_faces != after_faces:
        raise ValueError(f"{path}: original face geometry/material assignments changed")

    before_vertices = [
        line for line in lines
        if line.lstrip().startswith(("v ", "vt ", "vn ", "vp "))
    ]
    after_vertices = [
        line for line in normalized.splitlines(keepends=True)
        if line.lstrip().startswith(("v ", "vt ", "vn ", "vp "))
    ]
    if before_vertices != after_vertices:
        raise ValueError(f"{path}: vertex/UV/normal source lines changed")
    if output_face_count != len(before_face_materials):
        raise ValueError(f"{path}: face count changed")

    surfaces_after = count_godot_mesh_surfaces(normalized.splitlines())
    if surfaces_after != material_count or surfaces_after > surface_limit:
        raise ValueError(f"{path}: normalized OBJ still exceeds surface limit")

    path.write_text(normalized, encoding="utf-8", newline="")
    return {
        "path": str(path),
        "status": "NORMALIZED_IN_CI_WORKTREE",
        "original_sha256": digest(original),
        "normalized_sha256": digest(normalized),
        "surface_count_before": surfaces_before,
        "surface_count_after": surfaces_after,
        "material_count": material_count,
        "face_count": output_face_count,
        "usemtl_directives_before": usemtl_count,
        "object_directives_removed_for_single_mesh_import": object_count,
        "vertex_uv_normal_lines_preserved": True,
        "face_records_preserved": True,
        "material_face_assignments_preserved": True,
        "mtl_opacity_checked": True,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--surface-limit", type=int, default=256)
    args = parser.parse_args()
    if args.surface_limit < 1:
        parser.error("--surface-limit must be positive")

    assets_dir = args.root / "assets" / "environment"
    if not assets_dir.is_dir():
        raise SystemExit(f"Missing expected environment directory: {assets_dir}")

    entries: list[dict[str, Any]] = []
    for path in sorted(assets_dir.rglob("*.obj")):
        entries.append(normalize_obj(path, args.surface_limit))

    normalized = [
        entry for entry in entries
        if entry["status"] == "NORMALIZED_IN_CI_WORKTREE"
    ]
    report = {
        "scope": "PR1 validation worktree only; tracked source OBJ files are not changed by this CI step",
        "godot_import_mode": "ResourceImporterOBJ single-Mesh import (p_single_mesh=true)",
        "surface_limit": args.surface_limit,
        "obj_file_count": len(entries),
        "normalized_file_count": len(normalized),
        "files": entries,
        "geometry_and_material_preservation_verified": all(
            entry.get("vertex_uv_normal_lines_preserved", True)
            and entry.get("face_records_preserved", True)
            and entry.get("material_face_assignments_preserved", True)
            for entry in normalized
        ),
    }
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(json.dumps({
        "obj_file_count": report["obj_file_count"],
        "normalized_file_count": report["normalized_file_count"],
        "geometry_and_material_preservation_verified": report[
            "geometry_and_material_preservation_verified"
        ],
        "normalized_files": [
            {
                "path": entry["path"],
                "surfaces_before": entry["surface_count_before"],
                "surfaces_after": entry["surface_count_after"],
                "faces": entry["face_count"],
                "objects_removed": entry["object_directives_removed_for_single_mesh_import"],
            }
            for entry in normalized
        ],
        "skipped_files": [
            {"path": entry["path"], "status": entry["status"], "reason": entry.get("reason")}
            for entry in entries if entry["status"].startswith("SKIPPED")
        ],
    }, indent=2, ensure_ascii=False))
    return 0 if report["geometry_and_material_preservation_verified"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
