import datetime as dt
import unittest

from codeql_alert_inventory import evaluate, severity_for


class CodeQLAlertInventoryTests(unittest.TestCase):
    def setUp(self):
        self.alert = {
            "number": 17,
            "rule": {
                "id": "js/example-rule",
                "severity": "error",
                "security_severity_level": "high",
                "description": "A test alert",
            },
            "html_url": "https://github.com/example/repo/security/code-scanning/17",
            "most_recent_instance": {
                "ref": "refs/heads/main",
                "location": {"path": "src/example.js", "start_line": 22},
            },
        }
        self.today = dt.date(2026, 12, 12)

    def test_security_severity_is_authoritative(self):
        self.assertEqual(severity_for(self.alert), "high")

    def test_rule_severity_fallback_is_classified(self):
        alert = {"rule": {"severity": "warning"}}
        self.assertEqual(severity_for(alert), "medium")

    def test_unknown_severity_is_not_silently_accepted(self):
        alert = {"rule": {"severity": "unknown"}}
        self.assertEqual(severity_for(alert), "unclassified")

    def test_open_alert_requires_triage(self):
        rows, errors = evaluate([self.alert], [], self.today)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["triage"], "NEEDS_REMEDIATION")
        self.assertTrue(any("Untriaged" in error for error in errors))

    def test_valid_risk_acceptance_is_explicit_and_time_limited(self):
        accepted = [{
            "alert_number": 17,
            "ref": "refs/heads/main",
            "rule_id": "js/example-rule",
            "severity": "high",
            "rationale": "Temporary acceptance while a tracked upstream dependency fix is prepared.",
            "owner": "security-maintainer",
            "reviewed_on": "2026-12-12",
            "expires_on": "2027-01-12",
        }]
        rows, errors = evaluate([self.alert], accepted, self.today)
        self.assertEqual(rows[0]["triage"], "ACCEPTED_RISK")
        self.assertEqual(errors, [])

    def test_expired_acceptance_fails(self):
        accepted = [{
            "alert_number": 17,
            "ref": "refs/heads/main",
            "rule_id": "js/example-rule",
            "severity": "high",
            "rationale": "Temporary acceptance with a documented mitigation and owner.",
            "owner": "security-maintainer",
            "reviewed_on": "2026-11-01",
            "expires_on": "2026-12-01",
        }]
        _, errors = evaluate([self.alert], accepted, self.today)
        self.assertTrue(any("expired" in error for error in errors))

    def test_stale_acceptance_fails(self):
        accepted = [{
            "alert_number": 99,
            "ref": "refs/heads/main",
            "rule_id": "js/old-rule",
            "severity": "medium",
            "rationale": "Old acceptance that should be removed after the alert closes.",
            "owner": "security-maintainer",
            "reviewed_on": "2026-11-01",
            "expires_on": "2027-01-01",
        }]
        _, errors = evaluate([], accepted, self.today)
        self.assertTrue(any("Stale accepted-risk" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
