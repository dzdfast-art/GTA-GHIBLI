#!/usr/bin/env python3
"""Geometry-preserving OBJ surface consolidation for the PR1 validation build.

The default Godot "OBJ as Mesh" importer builds one Mesh. In that mode, each
usemtl/o boundary can commit a new mesh surface. This script consolidates
opaque material runs in a disposable CI checkout so the import can be tested
without changing PR #1's original assets.

Safety rules:
- only handles opaque OBJ materials (no transparency/map directives);
- refuses grouped OBJ files, faces without explicit materials, negative
  relative indices, smoothing-enabled geometry, and unsupported directives;
- retains the exact order and text of all vertex/UV/normal declarations;
- retains every face line and its exact material assignment;
- records original and normalized SHA-256 values for an audit trail.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from collections import Counter, OrderedDict
from pathlib import Path
from typing import Any

GEOMETRY_DIRECTIVES = ("v", "vt", "vn", "vp")
TRANSPARENCY_DIRECTIVES = re.compile(
    r"^\s*(?:d|Tr|map_d|map_Kd|map_Ka|map_Ke|map_bump|bump|disp|decal)\s+",
    re.IGNORECASE,
)


def sha256_text(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def inspect_material_libraries(obj_path: Path, header_lines: list[str]) -> tuple[bool, set[str], str]:
    libraries: list[str] = []
    for line in header_lines:
        stripped = line.strip()
        if stripped.startswith("mtllib "):
            libraries.extend(stripped.split()[1:])

    if not libraries:
        return False, set(), "no mtllib directive"

    materials: set[str] = set()
    for library in libraries:
        mtl_path = obj_path.parent / library
        if not mtl_path.is_file():
            return False, materials, f"missing material library: {library}"
        mtl_text = mtl_path.read_text(encoding="utf-8")
        for line_number, line in enumerate(mtl_text.splitlines(), start=1):
            if TRANSPARENCY_DIRECTIVES.match(line):
                return False, materials, (
                    f"transparency/texture directive in {library}:{line_number}; "
                    "material reordering is not considered safe"
                )
            stripped = line.strip()
            if stripped.startswith("newmtl "):
                materials.add(stripped.split(maxsplit=1)[1].strip())
    return True, materials, ""


def count_importer_surfaces(lines: list[str]) -> int:
    """Mirror Godot OBJ-as-Mesh flushes caused by usemtl/o at a face boundary."""
    pending_faces = False
    surfaces = 0
    for line in lines:
        fields = line.strip().split(maxsplit=1)
        if not fields:
            continue
        directive = fields[0]
        if directive in {"usemtl", "o"}:
            if pending_faces:
                surfaces += 1
                pending_faces = False
        elif directive == "f":
            pending_faces = True
    if pending_faces:
        surfaces += 1
    return surfaces


def face_has_negative_relative_index(face_line: str) -> bool:
    fields = face_line.strip().split()
    if not fields or fields[0] != "f":
        return False
    for vertex_ref in fields[1:]:
        for component in vertex_ref.split("/"):
            if component and component.startswith("-"):
                return True
    return False


def validate_positive_face_indices(face_line: str, counts: dict[str, int], context: str) -> None:
    fields = face_line.strip().split()
    for vertex_ref in fields[1:]:
        components = vertex_ref.split("/")
        expected_directives = ("v", "vt", "vn")
        for index, component in enumerate(components[:3]):
            if not component:
                continue
            try:
                value = int(component)
            except ValueError as exc:
                raise ValueError(f"{context}: invalid face index {component!r}") from exc
            if value <= 0:
                raise ValueError(f"{context}: non-positive/relative face index {value}")
            if value > counts[expected_directives[index]]:
                raise ValueError(
                    f"{context}: face index {value} exceeds "
                    f"{expected_directives[index]} count {counts[expected_directives[index]]}"
                )


def normalize_obj(path: Path, surface_limit: int) -> dict[str, Any]:
    original = path.read_text(encoding="utf-8")
    lines = original.splitlines(keepends=True)

    header: list[str] = []
    declarations: dict[str, list[str]] = {directive: [] for directive in GEOMETRY_DIRECTIVES}
    declaration_counts = {directive: 0 for directive in GEOMETRY_DIRECTIVES}
    faces_by_material: OrderedDict[str, list[str]] = OrderedDict()
    face_pairs: list[tuple[str, str]] = []
    active_material: str | None = None
    faces_started = False
    object_count = 0
    usemtl_count = 0
    group_count = 0
    smooth_enabled = False

    for line_number, line in enumerate(lines, start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            if not faces_started:
                header.append(line)
            continue

        fields = stripped.split(maxsplit=1)
        directive = fields[0]

        if directive in GEOMETRY_DIRECTIVES:
            declarations[directive].append(line)
            declaration_counts[directive] += 1
            continue

        if directive == "f":
            faces_started = True
            if smooth_enabled:
                return {
                    "path": str(path),
                    "status": "SKIPPED_SMOOTHING_ENABLED",
                    "reason": "smoothing is enabled; combining prior surface runs could change generated normals",
                    "surface_count_before": count_importer_surfaces(lines),
                    "object_directives": object_count,
                    "usemtl_directives": usemtl_count,
                }
            if active_material is None:
                return {
                    "path": str(path),
                    "status": "SKIPPED_FACE_WITHOUT_MATERIAL",
                    "reason": f"face without a usemtl directive at line {line_number}",
                    "surface_count_before": count_importer_surfaces(lines),
                    "object_directives": object_count,
                }
            if face_has_negative_relative_index(line):
                return {
                    "path": str(path),
                    "status": "SKIPPED_NEGATIVE_RELATIVE_INDEX",
                    "reason": f"negative relative face index at line {line_number}",
                    "surface_count_before": count_importer_surfaces(lines),
                }
            faces_by_material.setdefault(active_material, []).append(line)
            face_pairs.append((active_material, line.rstrip("\r\n")))
            continue

        if directive == "usemtl":
            if len(fields) != 2 or not fields[1].strip():
                return {
                    "path": str(path),
                    "status": "SKIPPED_MALFORMED_USEMTL",
                    "reason": f"malformed usemtl directive at line {line_number}",
                }
            active_material = fields[1].strip()
            faces_by_material.setdefault(active_material, [])
            usemtl_count += 1
            continue

        if directive == "o":
            object_count += 1
            # In the default single-Mesh import path, "o" flushes a surface
            # but does not create child nodes. All faces here have usemtl names.
            continue

        if directive == "s":
            smooth_value = fields[1].strip().lower() if len(fields) == 2 else ""
            if smooth_value != "off":
                smooth_enabled = True
            if not faces_started:
                header.append(line)
            elif smooth_value != "off":
                return {
                    "path": str(path),
                    "status": "SKIPPED_SMOOTHING_STATE_CHANGE",
                    "reason": f"unsupported smoothing state at line {line_number}",
                    "surface_count_before": count_importer_surfaces(lines),
                }
            continue

        if directive == "g":
            group_count += 1
            return {
                "path": str(path),
                "status": "SKIPPED_GROUP_DIRECTIVE",
                "reason": f"OBJ group directive at line {line_number} may affect surface naming",
                "surface_count_before": count_importer_surfaces(lines),
                "group_directives": group_count,
            }

        if directive == "mtllib":
            if faces_started:
                return {
                    "path": str(path),
                    "status": "SKIPPED_LATE_MTL_LIBRARY",
                    "reason": f"mtllib directive after faces at line {line_number}",
                    "surface_count_before": count_importer_surfaces(lines),
                }
            header.append(line)
            continue

        # These are harmless comments/material properties only before faces;
        # any other directive after faces could change geometry state.
        if faces_started:
            return {
                "path": str(path),
                "status": "SKIPPED_UNSUPPORTED_DIRECTIVE",
                "reason": f"directive {directive!r} after faces at line {line_number}",
                "surface_count_before": count_importer_surfaces(lines),
            }
        header.append(line)

    surface_count_before = count_importer_surfaces(lines)
    face_count = len(face_pairs)
    if face_count == 0:
        return {
            "path": str(path),
            "status": "SKIPPED_NO_FACES",
            "surface_count_before": surface_count_before,
            "object_directives": object_count,
        }

    if surface_count_before <= surface_limit:
        return {
            "path": str(path),
            "status": "UNCHANGED_WITHIN_SURFACE_LIMIT",
            "surface_count_before": surface_count_before,
            "surface_count_after": surface_count_before,
            "material_count": len(faces_by_material),
            "face_count": face_count,
            "object_directives": object_count,
        }

    opaque, known_materials, mtl_reason = inspect_material_libraries(path, header)
    if not opaque:
        return {
            "path": str(path),
            "status": "SKIPPED_MATERIAL_SAFETY_CHECK",
            "reason": mtl_reason,
            "surface_count_before": surface_count_before,
            "material_count": len(faces_by_material),
            "object_directives": object_count,
        }

    unresolved_materials = sorted(
        material for material in faces_by_material if material not in known_materials
    )
    # Unknown material names are retained exactly: Godot already imports these
    # as named surfaces without a resolved StandardMaterial3D. Do not invent or
    # substitute a material in this pass.

    if len(faces_by_material) > surface_limit:
        return {
            "path": str(path),
            "status": "SKIPPED_TOO_MANY_DISTINCT_MATERIALS",
            "surface_count_before": surface_count_before,
            "material_count": len(faces_by_material),
            "object_directives": object_count,
        }

    # Reordering v/vt/vn declarations is safe only with positive absolute
    # indices. Their order within each independent OBJ index stream is kept.
    for _, face_line in face_pairs:
        validate_positive_face_indices(
            face_line,
            declaration_counts,
            f"{path}:face",
        )

    output_lines = list(header)
    for directive in GEOMETRY_DIRECTIVES:
        output_lines.extend(declarations[directive])

    for material, material_faces in faces_by_material.items():
        output_lines.append(f"usemtl {material}\n")
        output_lines.extend(material_faces)

    normalized = "".join(output_lines)

    # Audit the result: declarations in each index stream are byte-for-byte,
    # all face records remain, and the face-to-material multiset is unchanged.
    for directive in GEOMETRY_DIRECTIVES:
        before = [line for line in lines if line.lstrip().startswith(directive + " ")]
        after = [line for line in normalized.splitlines(keepends=True)
                 if line.lstrip().startswith(directive + " ")]
        if before != after:
            raise ValueError(f"{path}: {directive} declaration stream changed")

    expected_faces = Counter(face_pairs)
    actual_faces: Counter[tuple[str, str]] = Counter()
    current_material: str | None = None
    for line in normalized.splitlines():
        stripped = line.strip()
        if stripped.startswith("usemtl "):
            current_material = stripped.split(maxsplit=1)[1].strip()
        elif stripped.startswith("f "):
            if current_material is None:
                raise ValueError(f"{path}: normalized face has no material")
            actual_faces[(current_material, stripped)] += 1
    if expected_faces != actual_faces:
        raise ValueError(f"{path}: face/material records changed")

    if len(actual_faces) != face_count:
        raise ValueError(f"{path}: face count changed")

    surface_count_after = count_importer_surfaces(normalized.splitlines())
    if surface_count_after != len(faces_by_material) or surface_count_after > surface_limit:
        raise ValueError(
            f"{path}: normalized surface count is {surface_count_after}, "
            f"expected {len(faces_by_material)}"
        )

    normalized_text_sha256 = sha256_text(normalized)
    path.write_text(normalized, encoding="utf-8", newline="")
    return {
        "path": str(path),
        "status": "NORMALIZED_IN_CI_WORKTREE",
        "original_sha256": sha256_text(original),
        "normalized_sha256": normalized_text_sha256,
        "surface_count_before": surface_count_before,
        "surface_count_after": surface_count_after,
        "material_count": len(faces_by_material),
        "face_count": face_count,
        "vertex_count": declaration_counts["v"],
        "uv_count": declaration_counts["vt"],
        "normal_count": declaration_counts["vn"],
        "object_directives_removed_for_single_mesh_import": object_count,
        "unresolved_materials_preserved": unresolved_materials,
        "vertex_uv_normal_streams_preserved": True,
        "face_records_preserved": True,
        "material_face_assignments_preserved": True,
        "opaque_material_library_verified": True,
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
        raise SystemExit(f"Missing environment asset directory: {assets_dir}")

    results = [
        normalize_obj(path, args.surface_limit)
        for path in sorted(assets_dir.rglob("*.obj"))
    ]
    normalized = [entry for entry in results if entry["status"] == "NORMALIZED_IN_CI_WORKTREE"]
    skipped = [entry for entry in results if entry["status"].startswith("SKIPPED")]

    report = {
        "scope": "Disposable PR1 verification worktree only; original PR1 assets are unchanged",
        "import_mode": "Godot ResourceImporterOBJ default single-Mesh import",
        "surface_limit": args.surface_limit,
        "obj_file_count": len(results),
        "normalized_file_count": len(normalized),
        "skipped_file_count": len(skipped),
        "files": results,
        "face_and_material_preservation_verified": all(
            entry.get("vertex_uv_normal_streams_preserved", True)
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
        "skipped_file_count": report["skipped_file_count"],
        "face_and_material_preservation_verified":
            report["face_and_material_preservation_verified"],
        "normalized_files": [
            {
                "path": entry["path"],
                "surfaces_before": entry["surface_count_before"],
                "surfaces_after": entry["surface_count_after"],
                "faces": entry["face_count"],
                "objects_removed": entry["object_directives_removed_for_single_mesh_import"],
                "unresolved_materials_preserved": entry["unresolved_materials_preserved"],
            }
            for entry in normalized
        ],
        "skipped_files": [
            {"path": entry["path"], "status": entry["status"], "reason": entry.get("reason")}
            for entry in skipped
        ],
    }, indent=2, ensure_ascii=False))

    return 0 if report["face_and_material_preservation_verified"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
