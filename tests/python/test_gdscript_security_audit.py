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

    def test_project_path_policy(self):
        self.assertTrue(safe_project_path("user://saves/state.json", ("user://",)))
        self.assertFalse(safe_project_path("user://../state.json", ("user://",)))
        self.assertFalse(safe_project_path("/tmp/state.json", ("res://", "user://")))


if __name__ == "__main__":
    unittest.main()
