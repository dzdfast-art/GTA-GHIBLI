import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools.gdscript_security_audit import audit_source, safe_project_path


class GDScriptSecurityAuditTests(unittest.TestCase):
    def test_safe_static_resource_load_is_allowed(self):
        source = 'extends Node\nconst ICON = load("res://assets/ui/icon.svg")\n'
        self.assertEqual(audit_source("scripts/demo.gd", source), [])

    def test_resource_traversal_is_rejected(self):
        source = 'extends Node\nvar resource = load("res://assets/../secret.tres")\n'
        self.assertTrue(any("unsafe static resource path" in x for x in audit_source("scripts/demo.gd", source)))

    def test_unreviewed_dynamic_load_is_rejected(self):
        source = 'extends Node\nfunc play(path: String):\n\treturn load(path)\n'
        self.assertTrue(any("unapproved dynamic resource-loading argument" in x for x in audit_source("scripts/demo.gd", source)))

    def test_absolute_file_path_is_rejected(self):
        source = 'extends Node\nvar file = FileAccess.open("/tmp/game.json", FileAccess.READ)\n'
        self.assertTrue(any("unsafe file path" in x for x in audit_source("scripts/demo.gd", source)))

    def test_unreviewed_dynamic_file_path_is_rejected(self):
        source = 'extends Node\nfunc save(path: String):\n\treturn FileAccess.open(path, FileAccess.WRITE)\n'
        self.assertTrue(any("unapproved dynamic path in FileAccess.open" in x for x in audit_source("scripts/demo.gd", source)))

    def test_process_execution_is_rejected(self):
        source = 'extends Node\nfunc run():\n\tOS.execute("tool", [], false)\n'
        self.assertTrue(any("forbidden process/eval API" in x for x in audit_source("scripts/demo.gd", source)))

    def test_dynamic_threaded_resource_load_is_rejected(self):
        source = 'extends Node\nfunc request(path):\n\tResourceLoader.load_threaded_request(path)\n'
        self.assertTrue(any("unapproved dynamic resource-loading" in x for x in audit_source("scripts/demo.gd", source)))

    def test_dynamic_config_file_destination_is_rejected(self):
        source = 'extends Node\nfunc save(path):\n\tvar config = ConfigFile.new()\n\tconfig.save(path)\n'
        self.assertTrue(any("unapproved dynamic ConfigFile path" in x for x in audit_source("scripts/demo.gd", source)))

    def test_typed_config_file_dynamic_destination_is_rejected(self):
        source = (
            'extends Node\n'
            'func save_config(path: String) -> void:\n'
            '\tvar config: ConfigFile = ConfigFile.new()\n'
            '\tconfig.save(path)\n'
        )
        self.assertTrue(any(
            "unapproved dynamic ConfigFile path" in x
            for x in audit_source("scripts/demo.gd", source)
        ))

    def test_typed_config_file_separate_initialization_is_rejected(self):
        source = (
            'extends Node\n'
            'var config: ConfigFile\n'
            'func save_config(path: String) -> void:\n'
            '\tconfig = ConfigFile.new()\n'
            '\tconfig.save(path)\n'
        )
        self.assertTrue(any(
            "unapproved dynamic ConfigFile path" in x
            for x in audit_source("scripts/demo.gd", source)
        ))

    def test_untyped_config_file_separate_initialization_is_rejected(self):
        source = (
            'extends Node\n'
            'var config\n'
            'func save_config(path: String) -> void:\n'
            '\tconfig = ConfigFile.new()\n'
            '\tconfig.save(path)\n'
        )
        self.assertTrue(any(
            "unapproved dynamic ConfigFile path" in x
            for x in audit_source("scripts/demo.gd", source)
        ))

    def test_exact_mira_voice_cache_directory_expression_is_allowed(self):
        source = (
            'extends Node\n'
            'const VOICE_CACHE_PATH := "user://voice_cache/mira_greeting_001.mp3"\n'
            'const DOWNLOAD_GUARDS := ["max_redirects = 0", "body_size_limit = MAX_VOICE_BYTES", "_is_approved_voice_url(url)", "_is_valid_mp3_response(headers, body)"]\n'
            'func create_cache_directory() -> void:\n'
            '\tDirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://voice_cache"))\n'
        )
        self.assertEqual(
            audit_source("scripts/characters/mira_npc.gd", source),
            [],
        )

    def test_exact_voice_cache_directory_expression_is_allowed(self):
        source = (
            'extends Node\n'
            'const VOICE_CACHE_DIRECTORY := "user://voice_cache/"\n'
            'const DOWNLOAD_GUARDS := ["max_redirects = 0", "body_size_limit = MAX_VOICE_BYTES", "_is_approved_voice_url(url)", "_is_valid_mp3_response(headers, body)"]\n'
            'func create_cache_directory() -> void:\n'
            '\tDirAccess.make_dir_recursive_absolute('
            'ProjectSettings.globalize_path(VOICE_CACHE_DIRECTORY.trim_suffix("/")))\n'
        )
        self.assertEqual(
            audit_source("scripts/characters/world_npc_actor.gd", source),
            [],
        )

    def test_voice_cache_prefix_does_not_allow_path_traversal(self):
        source = (
            'extends Node\n'
            'const VOICE_CACHE_DIRECTORY := "user://voice_cache/"\n'
            'const DOWNLOAD_GUARDS := ["max_redirects = 0", "body_size_limit = MAX_VOICE_BYTES", "_is_approved_voice_url(url)", "_is_valid_mp3_response(headers, body)"]\n'
            'func create_cache_directory() -> void:\n'
            '\tDirAccess.make_dir_recursive_absolute('
            'ProjectSettings.globalize_path("user://voice_cache/../../escape"))\n'
        )
        self.assertTrue(any(
            "directory creation destination is not allowlisted" in x
            for x in audit_source("scripts/characters/world_npc_actor.gd", source)
        ))

    def test_voice_cache_literal_prefix_is_not_an_allowlist(self):
        source = (
            'extends Node\n'
            'func create_cache_directory() -> void:\n'
            '\tDirAccess.make_dir_recursive_absolute("user://voice_cache/../../escape")\n'
        )
        self.assertTrue(any(
            "directory creation destination is not allowlisted" in x
            for x in audit_source("scripts/demo.gd", source)
        ))

    def test_project_path_policy(self):
        self.assertTrue(safe_project_path("user://saves/state.json", ("user://",)))
        self.assertFalse(safe_project_path("user://../state.json", ("user://",)))
        self.assertFalse(safe_project_path("/tmp/state.json", ("res://", "user://")))


    def test_diraccess_instance_remove_is_detected(self):
        source = (
            'extends Node\\n'
            'func cleanup() -> void:\\n'
            '\\tvar directory := DirAccess.open("user://saves")\\n'
            '\\tdirectory.remove("old.json")\\n'
        )
        self.assertTrue(any(
            "destructive DirAccess instance operation" in finding
            for finding in audit_source("scripts/demo.gd", source)
        ))

    def test_diraccess_instance_rename_is_detected_through_typed_handle(self):
        source = (
            'extends Node\\n'
            'var directory: DirAccess = DirAccess.open("user://saves")\\n'
            'func rotate() -> void:\\n'
            '\\tdirectory.rename("save.json", "save.bak")\\n'
        )
        self.assertTrue(any(
            "destructive DirAccess instance operation" in finding
            for finding in audit_source("scripts/demo.gd", source)
        ))

    def test_diraccess_handle_alias_is_detected(self):
        source = (
            'extends Node\\n'
            'func cleanup() -> void:\\n'
            '\\tvar directory := DirAccess.open("user://saves")\\n'
            '\\tvar alias := directory\\n'
            '\\talias.remove("old.json")\\n'
        )
        self.assertTrue(any(
            "destructive DirAccess instance operation" in finding
            for finding in audit_source("scripts/demo.gd", source)
        ))


if __name__ == "__main__":
    unittest.main()
