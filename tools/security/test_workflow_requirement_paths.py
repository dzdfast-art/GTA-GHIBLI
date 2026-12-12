"""Regression tests for paths referenced by GitHub Actions pip commands."""

from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"
REQUIREMENT_ARGUMENT = re.compile(
    r"""(?<![\w-])(?:-r|--requirement)(?:\s+|=)\s*["']?([^\s"'#]+)"""
)


class WorkflowRequirementPathTests(unittest.TestCase):
    def test_all_pip_requirement_references_resolve_to_tracked_files(self):
        missing: list[str] = []
        references: list[tuple[str, str]] = []

        for workflow in sorted(WORKFLOWS.glob("*.yml")):
            source = workflow.read_text(encoding="utf-8")
            for match in REQUIREMENT_ARGUMENT.finditer(source):
                raw_path = match.group(1)
                relative_workflow = workflow.relative_to(ROOT).as_posix()

                # Dynamic paths cannot be validated against the checked-out tree.
                if "$" in raw_path or "\${{" in raw_path:
                    missing.append(
                        f"{relative_workflow}: dynamic pip requirement path {raw_path!r}"
                    )
                    continue

                candidate = (ROOT / raw_path).resolve()
                if not candidate.is_relative_to(ROOT.resolve()):
                    missing.append(
                        f"{relative_workflow}: requirement path escapes repository: {raw_path!r}"
                    )
                    continue
                if not candidate.is_file():
                    missing.append(
                        f"{relative_workflow}: referenced requirement file does not exist: {raw_path!r}"
                    )
                    continue

                references.append((relative_workflow, raw_path))

        self.assertTrue(
            references,
            "Expected at least one pip -r/--requirement reference in workflow files.",
        )
        self.assertEqual(
            missing,
            [],
            "GitHub Actions workflows reference missing or unsafe pip requirement files:\n"
            + "\n".join(missing),
        )


if __name__ == "__main__":
    unittest.main()
