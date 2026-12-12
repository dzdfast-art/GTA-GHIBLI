#!/usr/bin/env python3
"""GDScript-specific security checks for the GTA GHIBLI project."""

from __future__ import annotations

import re
import sys
from pathlib import Path
from typing import Iterable

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION_ROOTS = (ROOT / "main.gd", ROOT / "scripts", ROOT / "web-edition" / "scripts")
DANGEROUS_CALLS = (
    re.compile(r"\bOS\s*\.\s*(?:execute|execute_with_pipe|create_process|kill)\s*\("),
    re.compile(r"\bJavaScriptBridge\s*\.\s*eval\s*\("),
    re.compile(r"\bExpression\s*\.\s*execute\s*\("),
)
DESTRUCTIVE_DIR_CALL = re.compile(r"\bDirAccess\s*\.\s*(?:remove|remove_absolute|rename|rename_absolute)\s*\(")
DIR_ACCESS_INSTANCE_MUTATION = re.compile(r"\b([A-Za-z_]\w*)\s*\.\s*(?:remove|rename)\s*\(")
CALL_PATTERNS = {
    "load": re.compile(r"(?<![\w.])load\s*\("),
    "ResourceLoader.load": re.compile(r"\bResourceLoader\s*\.\s*load\s*\("),
    "ResourceLoader.load_threaded_request": re.compile(r"\bResourceLoader\s*\.\s*load_threaded_request\s*\("),
    "FileAccess.open": re.compile(r"\bFileAccess\s*\.\s*open\s*\("),
    "FileAccess.open_compressed": re.compile(r"\bFileAccess\s*\.\s*open_compressed\s*\("),
    "FileAccess.open_encrypted": re.compile(r"\bFileAccess\s*\.\s*open_encrypted(?:_with_pass)?\s*\("),
    "FileAccess.file_exists": re.compile(r"\bFileAccess\s*\.\s*file_exists\s*\("),
    "FileAccess.get_file_as_string": re.compile(r"\bFileAccess\s*\.\s*get_file_as_string\s*\("),
    "FileAccess.get_file_as_bytes": re.compile(r"\bFileAccess\s*\.\s*get_file_as_bytes\s*\("),
    "DirAccess.open": re.compile(r"\bDirAccess\s*\.\s*open\s*\("),
    "DirAccess.get_files_at": re.compile(r"\bDirAccess\s*\.\s*get_files_at\s*\("),
    "DirAccess.get_directories_at": re.compile(r"\bDirAccess\s*\.\s*get_directories_at\s*\("),
    "DirAccess.make_dir_recursive_absolute": re.compile(r"\bDirAccess\s*\.\s*make_dir_recursive_absolute\s*\("),
}


def strip_comments(source: str) -> str:
    out: list[str] = []
    i = 0
    quote: str | None = None
    triple = False
    while i < len(source):
        if quote is None:
            if source.startswith('"""', i) or source.startswith("'''", i):
                quote, triple = source[i], True
                out.append(source[i:i + 3])
                i += 3
                continue
            ch = source[i]
            if ch in ("'", '"'):
                quote, triple = ch, False
                out.append(ch)
                i += 1
                continue
            if ch == "#":
                while i < len(source) and source[i] != "\n":
                    out.append(" ")
                    i += 1
                continue
            out.append(ch)
            i += 1
            continue
        if triple and source.startswith(quote * 3, i):
            out.append(quote * 3)
            i += 3
            quote, triple = None, False
            continue
        ch = source[i]
        out.append(ch)
        if ch == "\\":
            if i + 1 < len(source):
                out.append(source[i + 1])
                i += 2
            else:
                i += 1
            continue
        if not triple and ch == quote:
            quote = None
        i += 1
    return "".join(out)


def first_argument(source: str, opening_paren: int) -> str:
    i = opening_paren + 1
    start = i
    depth = 0
    quote: str | None = None
    triple = False
    while i < len(source):
        if quote is None:
            if source.startswith('"""', i) or source.startswith("'''", i):
                quote, triple = source[i], True
                i += 3
                continue
            ch = source[i]
            if ch in ("'", '"'):
                quote, triple = ch, False
            elif ch in "([{":
                depth += 1
            elif ch in ")]}":
                if ch == ")" and depth == 0:
                    return source[start:i].strip()
                depth = max(0, depth - 1)
            elif ch == "," and depth == 0:
                return source[start:i].strip()
            i += 1
            continue
        if triple and source.startswith(quote * 3, i):
            quote, triple = None, False
            i += 3
            continue
        ch = source[i]
        if ch == "\\":
            i += 2
            continue
        if not triple and ch == quote:
            quote = None
        i += 1
    return source[start:].strip()


def call_sites(source: str, name: str) -> Iterable[tuple[int, str]]:
    for match in CALL_PATTERNS[name].finditer(source):
        yield match.start(), first_argument(source, match.end() - 1)


def config_file_call_sites(source: str) -> Iterable[tuple[int, str]]:
    """Find load/save calls on declared or constructed ConfigFile variables.

    Handle inferred declarations, explicitly typed declarations, and variables
    initialized in a later statement. The scanner intentionally errs on the
    side of reviewing a variable when its declaration says it is a ConfigFile.
    """
    declared_variables = set(
        re.findall(r"(?m)^\s*(?:static\s+)?var\s+([A-Za-z_]\w*)\b", source)
    )
    variable_names: set[str] = set()
    for variable in declared_variables:
        escaped = re.escape(variable)
        typed_declaration = re.search(
            rf"(?m)^\s*(?:static\s+)?var\s+{escaped}\s*:\s*ConfigFile\b",
            source,
        )
        configfile_assignment = re.search(
            rf"(?m)^\s*(?:var\s+)?{escaped}\s*(?::=|=)\s*"
            rf"ConfigFile\s*\.\s*new\s*\(",
            source,
        )
        if typed_declaration or configfile_assignment:
            variable_names.add(variable)

    for variable in sorted(variable_names):
        pattern = re.compile(
            rf"\b{re.escape(variable)}\s*\.\s*(?:load|save)\s*\("
        )
        for match in pattern.finditer(source):
            yield match.start(), first_argument(source, match.end() - 1)



def dir_access_handle_names(source: str) -> set[str]:
    """Return variables that hold DirAccess objects, including simple aliases.

    GDScript exposes destructive instance methods on DirAccess handles
    (for example, directory.remove() and directory.rename()). Track typed
    handles, values returned by DirAccess.open(), and straightforward aliases
    so these calls cannot evade the direct static-call checks.
    """
    handles = set(
        re.findall(
            r"(?m)^\s*(?:@onready\s+)?(?:static\s+)?var\s+([A-Za-z_]\w*)\s*:\s*DirAccess\b",
            source,
        )
    )
    open_assignment = re.compile(
        r"(?m)^\s*(?:@onready\s+)?(?:var\s+)?([A-Za-z_]\w*)"
        r"\s*(?::\s*DirAccess\b)?\s*(?::=|=)\s*"
        r"DirAccess\s*\.\s*open\s*\("
    )
    handles.update(match.group(1) for match in open_assignment.finditer(source))

    # Resolve simple assignments such as: var alias := directory.
    alias_assignment = re.compile(
        r"(?m)^\s*(?:@onready\s+)?(?:var\s+)?([A-Za-z_]\w*)"
        r"\s*(?::\s*DirAccess\b)?\s*(?::=|=)\s*([A-Za-z_]\w*)\s*$"
    )
    changed = True
    while changed:
        changed = False
        for match in alias_assignment.finditer(source):
            target, origin = match.groups()
            if origin in handles and target not in handles:
                handles.add(target)
                changed = True
    return handles


def line_number(source: str, offset: int) -> int:
    return source.count("\n", 0, offset) + 1


def function_body(source: str, name: str) -> str:
    match = re.search(rf"(?m)^func\s+{re.escape(name)}\s*\([^)]*\)[^:\n]*:", source)
    if not match:
        return ""
    nxt = re.search(r"(?m)^func\s+\w+\s*\(", source[match.end():])
    end = match.end() + nxt.start() if nxt else len(source)
    return source[match.start():end]


def string_literal(value: str) -> str | None:
    value = value.strip()
    if len(value) >= 2 and value[0] in ("'", '"') and value[-1] == value[0]:
        if not value.startswith(value[0] * 3):
            return value[1:-1]
    return None


def safe_project_path(value: str, schemes: tuple[str, ...]) -> bool:
    return (
        value.startswith(schemes)
        and ".." not in value
        and "\\" not in value
        and "\n" not in value
        and "\r" not in value
    )


def _approved_local_path_helper(source: str, helper: str, prefix: str) -> bool:
    body = function_body(source, helper)
    prefix_constant = f'const LOCAL_VOICE_PATH_PREFIX := "{prefix}"' in source
    return (
        prefix_constant
        and "path.begins_with(LOCAL_VOICE_PATH_PREFIX)" in body
        and 'path.ends_with(".ogg")' in body
        and 'not path.contains("..")' in body
        and 'not path.contains("\\\\")' in body
        and 'not path.contains("\\n")' in body
        and 'not path.contains("\\r")' in body
    )


def _ambience_manifest_is_static(source: str) -> bool:
    match = re.search(r"(?s)const\s+FIELD_RECORDING_PATHS\s*:?=\s*\{(.*?)\n\}", source)
    if not match:
        return False
    paths = [
        value for value in re.findall(r'["\']([^"\']+)["\']', match.group(1))
        if value.startswith("res://")
    ]
    return len(paths) >= 36 and all(
        p.startswith("res://audio/ambience/") and p.endswith(".wav")
        and safe_project_path(p, ("res://",)) for p in paths
    )


def _dynamic_load_is_approved(path: str, source: str, arg: str) -> bool:
    if path == "scripts/audio/nature_ambience.gd" and arg == "path":
        body = function_body(source, "_play_field_recording_segment")
        load_at = body.find("load(path)")
        guarded = body[:load_at] if load_at >= 0 else ""
        return (
            _ambience_manifest_is_static(source)
            and "get_field_recording_paths(_field_recording_theme)" in body
            and "ResourceLoader.exists(path)" in guarded
        )
    if path == "scripts/characters/mira_npc.gd" and arg == "path":
        body = function_body(source, "_play_greeting_voice")
        load_at = body.find("load(path)")
        guarded = body[:load_at] if load_at >= 0 else ""
        return (
            _approved_local_path_helper(source, "_is_approved_local_voice_path", "res://assets/audio/dialogue/ar/")
            and "_is_approved_local_voice_path(path)" in guarded
            and "ResourceLoader.exists(path)" in guarded
        )
    if path == "scripts/characters/world_npc_actor.gd" and arg == "local_path":
        body = function_body(source, "_play_line_audio")
        load_at = body.find("load(local_path)")
        guarded = body[:load_at] if load_at >= 0 else ""
        return (
            _approved_local_path_helper(source, "_is_approved_local_voice_path", "res://audio/characters/")
            and "_is_approved_local_voice_path(local_path)" in guarded
            and "ResourceLoader.exists(local_path)" in guarded
        )
    return False


def _dynamic_file_path_is_approved(path: str, source: str, function: str, arg: str) -> bool:
    body = function_body(source, function)
    if not body:
        return False

    if path == "scripts/systems/npc_brain.gd" and arg == "path":
        helper = function_body(source, "_relationship_save_path")
        return (
            function in ("_load_relationship", "_save_relationship")
            and 'return "user://npc_relationships/%s.json" % safe_id' in helper
            and "stable_id.length() > 64" in helper
            and "character.is_valid_identifier()" in helper
            and "character.is_valid_int()" in helper
            and 'character == "_"' in helper
            and 'character == "-"' in helper
            and 'safe_id.contains("..")' in helper
        )

    if path == "scripts/world/side_activity_director.gd" and arg == "progress_save_path":
        helper = function_body(source, "_is_safe_progress_save_path")
        guard = "if not _is_safe_progress_save_path(progress_save_path):"
        return (
            function in ("_load_progress", "_save_progress")
            and guard in body
            and "return" in body[body.find(guard):body.find(guard) + 180]
            and 'path.begins_with("user://")' in helper
            and 'path.ends_with(".json")' in helper
            and 'not filename.contains("/")' in helper
            and 'not filename.contains("..")' in helper
        )

    if path == "scripts/characters/world_npc_actor.gd":
        helper = function_body(source, "_is_safe_voice_cache_path")
        helper_ok = (
            'const VOICE_CACHE_DIRECTORY := "user://voice_cache/"' in source
            and "path.begins_with(VOICE_CACHE_DIRECTORY)" in helper
            and 'path.ends_with(".mp3")' in helper
            and 'not path.contains("..")' in helper
        )
        if not helper_ok:
            return False
        if arg == "path":
            return function == "_play_cached" and "_is_safe_voice_cache_path(path)" in body
        if arg == "_pending_cache_path":
            return function == "_on_voice_downloaded" and "_is_safe_voice_cache_path(_pending_cache_path)" in body
        if arg == "cache_path":
            builder = function_body(source, "_cache_path")
            return (
                function == "_play_line_audio"
                and "_is_safe_voice_cache_path(cache_path)" in builder
                and "return cache_path" in builder
                and "cache_path := _cache_path(" in body
            )
    return False



def _directory_creation_is_approved(relative_path: str, source: str, arg: str) -> bool:
    """Allow only the two reviewed, source-derived persistence directories."""
    if relative_path == "scripts/characters/mira_npc.gd":
        return (
            arg == 'ProjectSettings.globalize_path("user://voice_cache")'
            and 'const VOICE_CACHE_PATH := "user://voice_cache/mira_greeting_001.mp3"' in source
        )

    if relative_path == "scripts/characters/world_npc_actor.gd":
        return (
            arg == 'ProjectSettings.globalize_path(VOICE_CACHE_DIRECTORY.trim_suffix("/"))'
            and 'const VOICE_CACHE_DIRECTORY := "user://voice_cache/"' in source
        )

    if relative_path == "scripts/systems/npc_brain.gd" and arg == "absolute_directory":
        body = function_body(source, "_save_relationship")
        helper = function_body(source, "_relationship_save_path")
        guard = "if path.is_empty():"
        directory_assignment = (
            "var absolute_directory := ProjectSettings.globalize_path(path.get_base_dir())"
        )
        directory_creation = "DirAccess.make_dir_recursive_absolute(absolute_directory)"
        guard_at = body.find(guard)
        assignment_at = body.find(directory_assignment)
        return (
            guard_at >= 0
            and assignment_at > guard_at
            and "return" in body[guard_at:assignment_at]
            and directory_assignment in body
            and directory_creation in body
            and body.count("absolute_directory") == 2
            and 'return "user://npc_relationships/%s.json" % safe_id' in helper
            and "stable_id.length() > 64" in helper
            and 'stable_id.contains("/")' in helper
            and 'stable_id.contains("\\\\")' in helper
            and 'stable_id.contains("..")' in helper
            and 'stable_id.contains(":")' in helper
            and "character.is_valid_identifier()" in helper
            and "character.is_valid_int()" in helper
            and "safe_id.is_empty()" in helper
            and "safe_id.length() > 64" in helper
            and 'safe_id.contains("..")' in helper
        )
    return False


def audit_source(relative_path: str, source: str) -> list[str]:
    clean = strip_comments(source)
    findings: list[str] = []

    for pattern in DANGEROUS_CALLS:
        for match in pattern.finditer(clean):
            findings.append(f"{relative_path}:{line_number(clean, match.start())}: forbidden process/eval API")
    for match in DESTRUCTIVE_DIR_CALL.finditer(clean):
        findings.append(f"{relative_path}:{line_number(clean, match.start())}: destructive DirAccess operation requires explicit security review")

    dir_access_handles = dir_access_handle_names(clean)
    for match in DIR_ACCESS_INSTANCE_MUTATION.finditer(clean):
        if match.group(1) in dir_access_handles:
            findings.append(
                f"{relative_path}:{line_number(clean, match.start())}: "
                "destructive DirAccess instance operation requires explicit security review"
            )

    for api in ("load", "ResourceLoader.load", "ResourceLoader.load_threaded_request"):
        for offset, arg in call_sites(clean, api):
            literal = string_literal(arg)
            if literal is not None:
                if not safe_project_path(literal, ("res://", "uid://")):
                    findings.append(f"{relative_path}:{line_number(clean, offset)}: unsafe static resource path in {api}: {literal!r}")
            elif api == "load" and _dynamic_load_is_approved(relative_path, clean, arg):
                continue
            else:
                findings.append(f"{relative_path}:{line_number(clean, offset)}: unapproved dynamic resource-loading argument in {api}: {arg!r}")

    constants = {
        m.group(1): m.group(3)
        for m in re.finditer(r"(?m)^\s*const\s+([A-Za-z_]\w*)\s*:?=\s*(['\"])(.*?)\2", clean)
    }

    file_apis = (
        "FileAccess.open",
        "FileAccess.open_compressed",
        "FileAccess.open_encrypted",
        "FileAccess.file_exists",
        "FileAccess.get_file_as_string",
        "FileAccess.get_file_as_bytes",
        "DirAccess.open",
        "DirAccess.get_files_at",
        "DirAccess.get_directories_at",
    )
    for api in file_apis:
        for offset, arg in call_sites(clean, api):
            literal = string_literal(arg)
            if literal is not None:
                if not safe_project_path(literal, ("res://", "user://")):
                    findings.append(f"{relative_path}:{line_number(clean, offset)}: unsafe file path in {api}: {literal!r}")
                continue
            if re.fullmatch(r"[A-Za-z_]\w*", arg):
                const_value = constants.get(arg)
                if const_value is not None:
                    if not safe_project_path(const_value, ("res://", "user://")):
                        findings.append(f"{relative_path}:{line_number(clean, offset)}: unsafe constant path {arg} in {api}")
                    continue
                function = ""
                for match in re.finditer(r"(?m)^func\s+(\w+)\s*\(", clean):
                    body = function_body(clean, match.group(1))
                    start = clean.find(body) if body else -1
                    if start >= 0 and start <= offset < start + len(body):
                        function = match.group(1)
                        break
                if _dynamic_file_path_is_approved(relative_path, clean, function, arg):
                    continue
            findings.append(f"{relative_path}:{line_number(clean, offset)}: unapproved dynamic path in {api}: {arg!r}")

    for offset, arg in config_file_call_sites(clean):
        literal = string_literal(arg)
        if literal is not None:
            if not safe_project_path(literal, ("res://", "user://")):
                findings.append(f"{relative_path}:{line_number(clean, offset)}: unsafe ConfigFile path: {literal!r}")
        elif not (
            re.fullmatch(r"[A-Za-z_]\w*", arg)
            and arg in constants
            and safe_project_path(constants[arg], ("res://", "user://"))
        ):
            findings.append(f"{relative_path}:{line_number(clean, offset)}: unapproved dynamic ConfigFile path: {arg!r}")

    for offset, arg in call_sites(clean, "DirAccess.make_dir_recursive_absolute"):
        if _directory_creation_is_approved(relative_path, clean, arg):
            continue
        findings.append(f"{relative_path}:{line_number(clean, offset)}: directory creation destination is not allowlisted: {arg!r}")

    if relative_path in ("scripts/characters/mira_npc.gd", "scripts/characters/world_npc_actor.gd"):
        for required in ("max_redirects = 0", "body_size_limit = MAX_VOICE_BYTES",
                         "_is_approved_voice_url(url)", "_is_valid_mp3_response(headers, body)"):
            if required not in clean:
                findings.append(f"{relative_path}: missing remote voice-download control: {required}")

    return findings


def production_gdscript_files() -> list[Path]:
    files: set[Path] = set()
    for root in PRODUCTION_ROOTS:
        if root.is_file() and root.suffix == ".gd":
            files.add(root)
        elif root.is_dir():
            files.update(p for p in root.rglob("*.gd") if ".godot" not in p.parts)
    return sorted(files)


def main() -> int:
    files = production_gdscript_files()
    findings: list[str] = []
    for file_path in files:
        relative = file_path.relative_to(ROOT).as_posix()
        try:
            findings.extend(audit_source(relative, file_path.read_text(encoding="utf-8")))
        except (OSError, UnicodeError) as exc:
            findings.append(f"{relative}: unable to read source: {exc}")
    print(f"GDScript security audit: {len(files)} production files scanned.")
    print(f"Security findings: {len(findings)}.")
    validator_path = ROOT / "scripts" / "systems" / "approved_voice_url.gd"
    try:
        validator = strip_comments(validator_path.read_text(encoding="utf-8"))
        for required in (
            'https://resource2.heygen.ai/',
            'url.begins_with(APPROVED_VOICE_URL_PREFIX)',
            'url.contains("@")',
            'url.contains("\\\\")',
            'url.contains("\\n")',
            'url.contains("\\r")',
        ):
            if required not in validator:
                findings.append(f"scripts/systems/approved_voice_url.gd: missing URL validation control: {required}")
    except (OSError, UnicodeError) as exc:
        findings.append(f"scripts/systems/approved_voice_url.gd: unable to read validator: {exc}")

    if findings:
        for finding in findings:
            print(f"::error::{finding}")
        return 1
    print("PASS: no unapproved dynamic loads, unsafe file paths, or blocked APIs found.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
