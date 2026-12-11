#!/usr/bin/env python3
"""Independent, non-extracting security inspection of GTA_GHIBLI_Starter_Pack.zip.

The scanner reads ZIP members in memory, never extracts archive paths, applies
resource limits, verifies CRCs, hashes each member, and checks for unsafe paths,
suspicious binary packages, debug leftovers, nested archives, and common secret
formats. Gitleaks remains a separate complementary control.
"""
from __future__ import annotations

import hashlib
import json
import re
import stat
import sys
import zipfile
from pathlib import Path, PurePosixPath

ARCHIVE = Path("GTA_GHIBLI_Starter_Pack.zip")
MAX_ARCHIVE_BYTES = 25 * 1024 * 1024
MAX_MEMBERS = 256
MAX_MEMBER_BYTES = 10 * 1024 * 1024
MAX_TOTAL_UNCOMPRESSED = 50 * 1024 * 1024
MAX_COMPRESSION_RATIO = 200

SENSITIVE_NAMES = {
    ".env", ".env.local", ".npmrc", ".pypirc", "id_rsa", "id_ed25519",
    "credentials.json", "service-account.json", "secrets.json",
}
SENSITIVE_SUFFIXES = {
    ".pem", ".key", ".p12", ".pfx", ".jks", ".keystore", ".ppk",
}
UNEXPECTED_BINARY_SUFFIXES = {
    ".apk", ".aab", ".exe", ".dll", ".so", ".dylib", ".dmp", ".core",
}
DEBUG_NAMES = {".ds_store", "thumbs.db", "desktop.ini"}
NESTED_ARCHIVE_SUFFIXES = {".zip", ".7z", ".rar", ".tar", ".gz", ".tgz"}

SECRET_PATTERNS = {
    "private-key": re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----"),
    "aws-access-key": re.compile(rb"\bAKIA[0-9A-Z]{16}\b"),
    "github-token": re.compile(rb"\bgh[pousr]_[A-Za-z0-9_]{20,}\b"),
    "slack-token": re.compile(rb"\bxox[baprs]-[A-Za-z0-9-]{10,}\b"),
    "google-api-key": re.compile(rb"\bAIza[0-9A-Za-z_-]{35}\b"),
}

def fail(message: str) -> None:
    print(f"STARTER_PACK_AUDIT=FAIL: {message}")
    raise SystemExit(1)

def safe_member_name(raw: str) -> str | None:
    if not raw or "\\x00" in raw or "\\\\" in raw:
        return "member name contains an empty value, NUL or backslash"
    if raw.startswith("/"):
        return "member path is absolute"
    parts = raw.split("/")
    if any(part in {"", ".", ".."} for part in parts):
        return "member path contains an empty or traversal component"
    if parts and re.match(r"^[A-Za-z]:", parts[0]):
        return "member path contains a Windows drive prefix"
    return None

def main() -> int:
    if not ARCHIVE.is_file():
        fail(f"required archive not found: {ARCHIVE}")
    archive_size = ARCHIVE.stat().st_size
    if archive_size <= 0 or archive_size > MAX_ARCHIVE_BYTES:
        fail(f"archive size outside policy: {archive_size} bytes")

    archive_hash = hashlib.sha256(ARCHIVE.read_bytes()).hexdigest()
    findings: list[str] = []
    manifest: list[dict[str, object]] = []
    seen_names: set[str] = set()
    total_uncompressed = 0

    try:
        with zipfile.ZipFile(ARCHIVE) as zf:
            infos = zf.infolist()
            if not infos:
                fail("archive is empty")
            if len(infos) > MAX_MEMBERS:
                fail(f"member count exceeds limit: {len(infos)}")
            for info in infos:
                raw_name = info.filename
                path_problem = safe_member_name(raw_name.rstrip("/"))
                if path_problem:
                    findings.append(f"unsafe-path:{raw_name}:{path_problem}")
                    continue

                normalized = raw_name.casefold()
                if normalized in seen_names:
                    findings.append(f"duplicate-path:{raw_name}")
                seen_names.add(normalized)

                if info.flag_bits & 0x1:
                    findings.append(f"encrypted-member:{raw_name}")
                mode = (info.external_attr >> 16) & 0xFFFF
                if stat.S_ISLNK(mode):
                    findings.append(f"symlink-member:{raw_name}")

                lower_name = raw_name.lower()
                basename = PurePosixPath(lower_name).name
                suffix = PurePosixPath(lower_name).suffix
                if basename in SENSITIVE_NAMES or basename.startswith('.env.') or suffix in SENSITIVE_SUFFIXES:
                    findings.append(f"sensitive-filename:{raw_name}")
                if basename in DEBUG_NAMES or "/.git/" in f"/{lower_name}" or "/.godot/" in f"/{lower_name}":
                    findings.append(f"debug-or-vcs-artifact:{raw_name}")
                if suffix in UNEXPECTED_BINARY_SUFFIXES:
                    findings.append(f"unexpected-binary-package:{raw_name}")
                if suffix in NESTED_ARCHIVE_SUFFIXES:
                    findings.append(f"nested-archive-requires-independent-review:{raw_name}")

                if info.is_dir():
                    manifest.append({"path": raw_name, "directory": True})
                    continue

                if info.file_size > MAX_MEMBER_BYTES:
                    findings.append(f"member-size-limit:{raw_name}:{info.file_size}")
                    continue
                total_uncompressed += info.file_size
                if total_uncompressed > MAX_TOTAL_UNCOMPRESSED:
                    fail(f"total uncompressed size exceeds {MAX_TOTAL_UNCOMPRESSED} bytes")
                ratio = info.file_size / max(info.compress_size, 1)
                if info.file_size > 1024 * 1024 and ratio > MAX_COMPRESSION_RATIO:
                    findings.append(f"compression-ratio:{raw_name}:{ratio:.1f}")

                # Stream bounded chunks so a corrupt or deceptive central
                # directory cannot cause an unbounded decompression read.
                chunks: list[bytes] = []
                actual_size = 0
                with zf.open(info, "r") as member:
                    while True:
                        chunk = member.read(64 * 1024)
                        if not chunk:
                            break
                        actual_size += len(chunk)
                        if actual_size > MAX_MEMBER_BYTES:
                            findings.append(f"member-actual-size-limit:{raw_name}:{actual_size}")
                            chunks.clear()
                            break
                        chunks.append(chunk)

                data = b"".join(chunks)
                if actual_size != info.file_size:
                    findings.append(f"member-size-metadata-mismatch:{raw_name}:{info.file_size}:{actual_size}")
                    continue
                if not chunks and actual_size:
                    continue

                for label, pattern in SECRET_PATTERNS.items():
                    if pattern.search(data):
                        findings.append(f"secret-pattern:{label}:{raw_name}")

                manifest.append({
                    "path": raw_name,
                    "compressed_bytes": info.compress_size,
                    "uncompressed_bytes": actual_size,
                    "sha256": hashlib.sha256(data).hexdigest(),
                })
    except (OSError, zipfile.BadZipFile, RuntimeError, ValueError) as exc:
        fail(f"could not safely inspect ZIP: {type(exc).__name__}: {exc}")

    report = {
        "archive": str(ARCHIVE),
        "archive_bytes": archive_size,
        "archive_sha256": archive_hash,
        "members": len(manifest),
        "uncompressed_bytes": total_uncompressed,
        "files": manifest,
        "findings": findings,
        "method": "in-memory ZIP inspection; no extraction",
    }
    print("STARTER_PACK_AUDIT=" + json.dumps(report, ensure_ascii=False, sort_keys=True))
    if findings:
        print("STARTER_PACK_AUDIT=FAIL")
        return 1
    print("STARTER_PACK_AUDIT=PASS")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
