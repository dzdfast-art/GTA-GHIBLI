#!/usr/bin/env python3
"""Safely extract tracked ZIP/APK/AAB containers for a content-level secret scan.

Limits are intentionally conservative for a CI runner. The extractor rejects
path traversal, absolute paths, Windows separators, symlinks, duplicate members,
and archives exceeding the configured expansion limits.
"""
from __future__ import annotations

import argparse
import stat
import zipfile
from pathlib import Path, PurePosixPath

MAX_ENTRIES_PER_ARCHIVE = 10_000
MAX_TOTAL_UNCOMPRESSED = 200 * 1024 * 1024
MAX_SINGLE_FILE = 100 * 1024 * 1024
CHUNK_SIZE = 1024 * 1024
MAX_NESTED_ARCHIVE_DEPTH = 2


def _safe_member_path(name: str) -> tuple[str, ...]:
    if not name or "\\" in name or name.startswith("/"):
        raise ValueError(f"unsafe archive member path: {name!r}")
    path = PurePosixPath(name)
    if path.is_absolute() or any(part in ("", ".", "..") for part in path.parts):
        raise ValueError(f"unsafe archive member path: {name!r}")
    if path.parts and ":" in path.parts[0]:
        raise ValueError(f"drive-qualified archive member path: {name!r}")
    return path.parts


def _extract_zip(
    archive: Path,
    destination: Path,
    remaining_budget: list[int],
) -> None:
    if not zipfile.is_zipfile(archive):
        raise ValueError(f"not a valid ZIP container: {archive}")
    destination.mkdir(parents=True, exist_ok=False)
    root = destination.resolve()
    seen: set[tuple[str, ...]] = set()

    with zipfile.ZipFile(archive) as source:
        members = source.infolist()
        if len(members) > MAX_ENTRIES_PER_ARCHIVE:
            raise ValueError(f"too many entries in archive: {archive}")
        for info in members:
            parts = _safe_member_path(info.filename.rstrip("/"))
            if parts in seen:
                raise ValueError(f"duplicate archive member: {info.filename}")
            seen.add(parts)

            mode = (info.external_attr >> 16) & 0xFFFF
            if stat.S_ISLNK(mode):
                raise ValueError(f"symlink member is not allowed: {info.filename}")

            target = root.joinpath(*parts)
            if not target.resolve().is_relative_to(root):
                raise ValueError(f"archive path escapes extraction root: {info.filename}")

            if info.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue

            if info.file_size < 0 or info.file_size > MAX_SINGLE_FILE:
                raise ValueError(f"archive member exceeds file-size limit: {info.filename}")
            if info.file_size > remaining_budget[0]:
                raise ValueError("combined archive expansion limit exceeded")

            target.parent.mkdir(parents=True, exist_ok=True)
            written = 0
            with source.open(info, "r") as source_file, target.open("xb") as target_file:
                while True:
                    chunk = source_file.read(CHUNK_SIZE)
                    if not chunk:
                        break
                    written += len(chunk)
                    if written > info.file_size or written > MAX_SINGLE_FILE:
                        raise ValueError(f"expanded member exceeded declared size: {info.filename}")
                    target_file.write(chunk)
            if written != info.file_size:
                raise ValueError(f"expanded member size mismatch: {info.filename}")
            remaining_budget[0] -= written


def extract_archives(archives: list[Path], output: Path) -> int:
    output.mkdir(parents=True, exist_ok=True)
    remaining_budget = [MAX_TOTAL_UNCOMPRESSED]
    queue: list[tuple[Path, int]] = [(p, 0) for p in archives]
    extracted_count = 0

    while queue:
        archive, depth = queue.pop(0)
        extracted_count += 1
        if extracted_count > 100:
            raise ValueError("archive count limit exceeded")
        destination = output / f"archive-{extracted_count:03d}-{archive.stem}"
        _extract_zip(archive, destination, remaining_budget)

        if depth < MAX_NESTED_ARCHIVE_DEPTH:
            nested = [
                candidate
                for candidate in destination.rglob("*")
                if candidate.is_file() and candidate.suffix.lower() in {".zip", ".apk", ".aab"}
            ]
            queue.extend((candidate, depth + 1) for candidate in nested)

    print(f"ARCHIVES_EXTRACTED={extracted_count}")
    print(f"UNCOMPRESSED_BYTES={MAX_TOTAL_UNCOMPRESSED - remaining_budget[0]}")
    return extracted_count


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("archives", nargs="+", type=Path)
    args = parser.parse_args()
    count = extract_archives(args.archives, args.output)
    if count == 0:
        print("No archive contents to scan.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        raise SystemExit(f"ARCHIVE_SCAN_PREPARATION_FAILED: {error}")
