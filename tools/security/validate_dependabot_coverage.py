#!/usr/bin/env python3
"""Fail CI when a tracked npm/Python dependency manifest lacks Dependabot coverage."""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path, PurePosixPath
from typing import Iterable

DEPENDABOT_PATH = Path(".github/dependabot.yml")


def ecosystem_directory(path: str) -> tuple[str, str] | None:
    """Return the Dependabot ecosystem and directory for a tracked manifest."""
    item = PurePosixPath(path)
    name = item.name.lower()
    parent = item.parent.as_posix()
    directory = "/" if parent == "." else f"/{parent}"

    if name in {
        "package.json", "package-lock.json", "npm-shrinkwrap.json",
        "yarn.lock", "pnpm-lock.yaml",
    }:
        return "npm", directory

    if (
        name.startswith("requirements") and name.endswith(".txt")
    ) or name in {
        "pyproject.toml", "pipfile", "pipfile.lock", "poetry.lock",
        "setup.py", "setup.cfg",
    }:
        return "pip", directory

    return None


def parse_dependabot_entries(text: str) -> list[tuple[str, str]]:
    """Parse the ecosystem/directory pairs from the repository's simple YAML file."""
    blocks = re.split(r"(?m)^  - package-ecosystem:\s*", text)[1:]
    entries: list[tuple[str, str]] = []
    for block in blocks:
        lines = block.splitlines()
        ecosystem = lines[0].strip().strip("\"'")
        directory_match = re.search(r"(?m)^    directory:\s*([^\s#]+)", block)
        if not directory_match:
            raise ValueError(f"Dependabot entry for {ecosystem!r} has no directory")
        directory = directory_match.group(1).strip("\"'")
        schedule_match = re.search(
            r"(?ms)^    schedule:\s*\n(.*?)(?=^    [A-Za-z_-]+:|\Z)",
            block,
        )
        if not schedule_match or not re.search(
            r"(?m)^      interval:\s*weekly\s*$", schedule_match.group(1)
        ):
            raise ValueError(
                f"Dependabot entry {ecosystem}:{directory} must use a weekly schedule"
            )
        entries.append((ecosystem, directory))

    if not entries:
        raise ValueError("No Dependabot update entries were found")
    if len(entries) != len(set(entries)):
        raise ValueError("Duplicate Dependabot ecosystem/directory entry")
    return entries


def validate_coverage(entries: Iterable[tuple[str, str]],
                      tracked_paths: Iterable[str]) -> list[str]:
    configured = set(entries)
    required = {
        ("github-actions", "/"),
        *(
            pair for path in tracked_paths
            if (pair := ecosystem_directory(path)) is not None
        ),
    }
    errors = [
        f"Missing Dependabot entry: ecosystem={ecosystem}, directory={directory}"
        for ecosystem, directory in sorted(required - configured)
    ]
    errors.extend(
        f"Unused Dependabot entry: ecosystem={ecosystem}, directory={directory}"
        for ecosystem, directory in sorted(configured - required)
    )
    return errors


def tracked_paths(root: Path) -> list[str]:
    result = subprocess.run(
        ["git", "ls-files", "-z"],
        cwd=root,
        check=True,
        capture_output=True,
    )
    return [
        item.decode("utf-8")
        for item in result.stdout.split(b"\0")
        if item
    ]


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    config_path = root / DEPENDABOT_PATH
    try:
        entries = parse_dependabot_entries(config_path.read_text(encoding="utf-8"))
        paths = tracked_paths(root)
        errors = validate_coverage(entries, paths)
    except (OSError, UnicodeError, subprocess.CalledProcessError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    if errors:
        for error in errors:
            print(f"::error::{error}")
        return 1

    monitored = sorted({
        ("github-actions", "/"),
        *(
            pair for path in paths if (pair := ecosystem_directory(path)) is not None
        ),
    })
    print(f"PASS: {len(monitored)} tracked dependency-manifest locations are covered by Dependabot.")
    for ecosystem, directory in monitored:
        print(f"- {ecosystem}: {directory}")
    print("PASS: every entry uses a weekly schedule; no missing or unused entry.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
