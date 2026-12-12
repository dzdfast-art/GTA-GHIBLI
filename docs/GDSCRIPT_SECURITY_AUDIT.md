# GDScript security analysis

## Scope

GitHub CodeQL does not currently support GDScript. The CodeQL workflow therefore
continues to analyze supported languages and GitHub Actions workflows; it must
not declare a GDScript CodeQL language that the platform cannot analyze.

The GDScript static security analysis workflow adds these checks:

1. gdparse parses every tracked .gd file, including production scripts, tests,
   and the independent web edition.
2. tools/gdscript_security_audit.py scans production GDScript for unapproved
   dynamic load() calls, unsafe file paths, process/evaluation APIs,
   destructive directory operations, unexpected directory destinations, and
   regressions in remote voice download controls.
3. Python unit tests verify rejection of unsafe source examples.
4. A Godot headless regression script exercises the actual path validators.

## Reviewed runtime paths

- scripts/characters/mira_npc.gd only loads local voice assets below
  res://assets/audio/dialogue/ar/. Remote downloads remain restricted to the
  approved HTTPS provider, disable redirects, cap the response at 2 MiB, and
  validate content type and MP3 signatures before caching below user://.
- scripts/characters/world_npc_actor.gd confines local voice resources to
  res://audio/characters/ and generated cache paths to user://voice_cache/.
- scripts/systems/npc_brain.gd bounds relationship persistence identifiers
  before constructing user://npc_relationships/ paths.
- scripts/world/side_activity_director.gd restricts its configurable save
  target to one .json file directly below user://.
- scripts/audio/nature_ambience.gd selects recordings only from the fixed
  FIELD_RECORDING_PATHS manifest under res://audio/ambience/.
- scripts/audio/wildlife_voice.gd uses a fixed species-to-resource allowlist.
- scripts/world/open_world_regions.gd uses fixed region-to-resource mappings.

## Limitations

These checks are a repository-specific security gate, not a general-purpose
taint analyzer or a substitute for manual security review. The custom audit
fails closed for new dynamic path patterns so a reviewer must add an explicit
allowlist and tests before introducing them. Godot headless import/parser and
runtime tests remain necessary because a third-party parser may lag engine
syntax or semantics.
