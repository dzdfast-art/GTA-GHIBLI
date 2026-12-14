#!/usr/bin/env python3
"""Fail-closed inventory and triage of open CodeQL alerts across repository refs."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from collections import Counter
from pathlib import Path
from typing import Any

API_VERSION = "2022-11-28"
SEVERITIES = ("critical", "high", "medium", "low", "unclassified")
SEVERITY_MAP = {
    "critical": "critical", "high": "high", "medium": "medium",
    "moderate": "medium", "low": "low",
    "error": "high", "warning": "medium", "note": "low",
}


def severity_for(alert: dict[str, Any]) -> str:
    rule = alert.get("rule") or {}
    security_level = str(rule.get("security_severity_level") or "").lower()
    if security_level in SEVERITIES:
        return security_level
    return SEVERITY_MAP.get(str(rule.get("severity") or "").lower(), "unclassified")


def api_get(api_url: str, token: str, path: str, params: dict[str, Any] | None = None) -> Any:
    query = urllib.parse.urlencode(params or {})
    url = api_url.rstrip("/") + path + (("?" + query) if query else "")
    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {token}",
            "X-GitHub-Api-Version": API_VERSION,
            "User-Agent": "GTA-GHIBLI-CodeQL-Alert-Inventory",
        },
        method="GET",
    )
    try:
        with urllib.request.urlopen(request, timeout=40) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:1000]
        raise RuntimeError(f"GitHub API returned HTTP {exc.code} for {path}: {detail}") from exc
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        raise RuntimeError(f"GitHub API request failed for {path}: {exc}") from exc


def api_list(api_url: str, token: str, path: str,
             filters: dict[str, Any] | None = None) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for page in range(1, 1001):
        params = dict(filters or {})
        params.update({"per_page": 100, "page": page})
        payload = api_get(api_url, token, path, params)
        if not isinstance(payload, list):
            raise RuntimeError(f"Expected a JSON array from {path}; received {type(payload).__name__}")
        result.extend(item for item in payload if isinstance(item, dict))
        if len(payload) < 100:
            return result
    raise RuntimeError(f"Pagination safety limit reached for {path}")


def fetch_all_open_alerts(api_url: str, token: str, repo_path: str,
                          refs: list[str]) -> list[dict[str, Any]]:
    """Fetch open CodeQL alerts from each explicit branch/analysis ref.

    GitHub's repository alerts endpoint defaults to the default branch when
    ref is omitted. Query every discovered branch and analysis ref explicitly
    so branches without a recorded CodeQL analysis are not silently skipped.
    """
    alerts: list[dict[str, Any]] = []
    seen: set[tuple[str, str]] = set()
    for ref in sorted(set(refs)):
        ref_alerts = api_list(
            api_url,
            token,
            repo_path + "/code-scanning/alerts",
            {"tool_name": "CodeQL", "state": "open", "ref": ref},
        )
        for alert in ref_alerts:
            number = alert.get("number")
            if number is None:
                raise RuntimeError("An open CodeQL alert is missing its alert number")
            instance = alert.get("most_recent_instance") or {}
            instance_ref = str(instance.get("ref") or ref)
            if instance_ref != ref:
                raise RuntimeError(
                    f"CodeQL alert #{number} returned ref {instance_ref!r} "
                    f"for explicit query ref {ref!r}; refusing inconsistent inventory."
                )
            key = key_for(ref, number)
            if key in seen:
                continue
            seen.add(key)
            instance["ref"] = ref
            alert["most_recent_instance"] = instance
            alerts.append(alert)
    return alerts


def key_for(ref: str, number: Any) -> tuple[str, str]:
    return ref, str(number)


def load_triage(path: Path) -> list[dict[str, Any]]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise RuntimeError(f"Cannot read triage file {path}: {exc}") from exc
    if not isinstance(data, dict) or data.get("schema_version") != 1:
        raise RuntimeError("Triage file must be an object with schema_version: 1")
    risks = data.get("accepted_risks")
    if not isinstance(risks, list) or any(not isinstance(item, dict) for item in risks):
        raise RuntimeError("accepted_risks must be an array of JSON objects")
    return risks


def parse_date(value: Any, field: str, key: str) -> dt.date:
    if not isinstance(value, str):
        raise RuntimeError(f"Accepted risk {key}: {field} must be YYYY-MM-DD")
    try:
        return dt.date.fromisoformat(value)
    except ValueError as exc:
        raise RuntimeError(f"Accepted risk {key}: {field} must be YYYY-MM-DD") from exc


def evaluate(alerts: list[dict[str, Any]], accepted_risks: list[dict[str, Any]],
             today: dt.date) -> tuple[list[dict[str, Any]], list[str]]:
    by_key: dict[tuple[str, str], dict[str, Any]] = {}
    for alert in alerts:
        instance = alert.get("most_recent_instance") or {}
        ref = str(instance.get("ref") or "")
        number = alert.get("number")
        if not ref or number is None:
            raise RuntimeError("A CodeQL alert is missing its ref or alert number")
        by_key[key_for(ref, number)] = alert

    risks_by_key: dict[tuple[str, str], dict[str, Any]] = {}
    errors: list[str] = []
    for risk in accepted_risks:
        ref = str(risk.get("ref") or "")
        number = risk.get("alert_number")
        if not ref or number is None:
            errors.append("An accepted-risk record is missing ref or alert_number")
            continue
        key = key_for(ref, number)
        if key in risks_by_key:
            errors.append(f"Duplicate accepted-risk record for {ref} alert #{number}")
            continue
        risks_by_key[key] = risk
        alert = by_key.get(key)
        if alert is None:
            errors.append(f"Stale accepted-risk record: {ref} alert #{number} is not currently open")
            continue

        rule_id = str((alert.get("rule") or {}).get("id") or "")
        actual_severity = severity_for(alert)
        if str(risk.get("rule_id") or "") != rule_id:
            errors.append(f"{ref} alert #{number}: accepted-risk rule_id does not match")
        if str(risk.get("severity") or "").lower() != actual_severity:
            errors.append(f"{ref} alert #{number}: accepted-risk severity does not match")
        rationale = risk.get("rationale")
        owner = risk.get("owner")
        if not isinstance(rationale, str) or len(rationale.strip()) < 20:
            errors.append(f"{ref} alert #{number}: rationale must contain at least 20 characters")
        if not isinstance(owner, str) or not owner.strip():
            errors.append(f"{ref} alert #{number}: owner is required")
        reviewed = parse_date(risk.get("reviewed_on"), "reviewed_on", f"{ref} alert #{number}")
        expires = parse_date(risk.get("expires_on"), "expires_on", f"{ref} alert #{number}")
        if reviewed > today:
            errors.append(f"{ref} alert #{number}: reviewed_on is in the future")
        if expires <= today:
            errors.append(f"{ref} alert #{number}: risk acceptance expired on {expires.isoformat()}")
        if expires <= reviewed:
            errors.append(f"{ref} alert #{number}: expires_on must be later than reviewed_on")

    rows: list[dict[str, Any]] = []
    for key, alert in sorted(by_key.items(), key=lambda item: (item[0][0], int(item[0][1]))):
        instance = alert.get("most_recent_instance") or {}
        location = instance.get("location") or {}
        risk = risks_by_key.get(key)
        rows.append({
            "number": alert.get("number"),
            "ref": key[0],
            "severity": severity_for(alert),
            "rule_id": (alert.get("rule") or {}).get("id", "unknown"),
            "description": (alert.get("rule") or {}).get("description", ""),
            "path": location.get("path", ""),
            "line": location.get("start_line"),
            "url": alert.get("html_url") or alert.get("url", ""),
            "triage": "ACCEPTED_RISK" if risk else "NEEDS_REMEDIATION",
            "rationale": (risk or {}).get("rationale", ""),
            "owner": (risk or {}).get("owner", ""),
            "expires_on": (risk or {}).get("expires_on", ""),
        })
        if not risk:
            errors.append(
                f"Untriaged open CodeQL alert: {key[0]} alert #{alert.get('number')} "
                f"({severity_for(alert)}, {(alert.get('rule') or {}).get('id', 'unknown')})"
            )

    for row in rows:
        if row["severity"] == "unclassified":
            errors.append(f"{row['ref']} alert #{row['number']}: severity could not be classified")
    return rows, errors


def clean(value: Any) -> str:
    return str(value if value is not None else "").replace("|", "\\|").replace("\n", " ")


def write_outputs(summary_path: Path | None, output_path: Path | None, repo: str,
                  default_branch: str, branches: list[str],
                  analyses_by_ref: dict[str, dict[str, Any]],
                  rows: list[dict[str, Any]], errors: list[str]) -> None:
    counts = Counter(row["severity"] for row in rows)
    refs_queried = sorted(
        {f"refs/heads/{name}" for name in branches}
        | set(analyses_by_ref)
        | {f"refs/heads/{default_branch}"}
    )
    lines = [
        "# CodeQL open-alert inventory", "",
        f"- Repository: {repo}",
        f"- Default branch: {default_branch}",
        f"- Repository branches discovered: **{len(branches)}**",
        f"- Refs with recorded CodeQL analysis: **{len(analyses_by_ref)}**",
        f"- Open CodeQL alerts across queried refs: **{len(rows)}**",
        "- Alert query scope: explicit per-ref queries across all discovered branches and CodeQL analysis refs.",
        f"- Distinct refs queried: **{len(refs_queried)}**", "",
        "## Severity classification", "",
        "| Critical | High | Medium | Low | Unclassified |",
        "|---:|---:|---:|---:|---:|",
        f"| {counts['critical']} | {counts['high']} | {counts['medium']} | {counts['low']} | {counts['unclassified']} |",
        "", "## Latest CodeQL analysis by ref", "",
        "| Ref | Analysis date | Results | Rules | Commit |",
        "|---|---|---:|---:|---|",
    ]
    for ref, analysis in sorted(analyses_by_ref.items()):
        lines.append(
            f"| {clean(ref)} | {clean(analysis.get('created_at'))} | "
            f"{clean(analysis.get('results_count'))} | {clean(analysis.get('rules_count'))} | "
            f"{clean(str(analysis.get('commit_sha') or '')[:12])} |"
        )
    if not analyses_by_ref:
        lines.append("| No CodeQL analyses returned | — | — | — | — |")

    analyzed_branches = {ref for ref in analyses_by_ref if ref.startswith("refs/heads/")}
    not_analyzed = [f"refs/heads/{name}" for name in branches
                    if f"refs/heads/{name}" not in analyzed_branches]
    lines.extend([
        "", "## Branches without a recorded CodeQL analysis", "",
        f"Count: **{len(not_analyzed)}**. These branches are outside the current CodeQL analysis coverage; zero alerts must not be inferred for them.",
    ])
    lines.extend([f"- {clean(ref)}" for ref in not_analyzed] or
                 ["- All repository branches have at least one recorded CodeQL analysis."])

    lines.extend([
        "", "## Alert-by-alert triage", "",
        "| Severity | Alert | Rule | Location | Ref | Disposition |",
        "|---|---:|---|---|---|---|",
    ])
    if rows:
        for row in rows:
            location = row["path"] or "location unavailable"
            if row["line"]:
                location = f"{location}:{row['line']}"
            label = f"[#{row['number']}]({row['url']})" if row["url"] else f"#{row['number']}"
            disposition = "Accepted risk" if row["triage"] == "ACCEPTED_RISK" else "FIX REQUIRED"
            lines.append(
                f"| **{clean(row['severity'].upper())}** | {label} | {clean(row['rule_id'])} | "
                f"{clean(location)} | {clean(row['ref'])} | {disposition} |"
            )
            if row["triage"] == "ACCEPTED_RISK":
                lines.append(
                    f"| Rationale |  | {clean(row['rationale'])} | "
                    f"Owner: {clean(row['owner'])} | Expires: {clean(row['expires_on'])} |  |"
                )
    else:
        lines.append("| — | — | — | — | — | No open CodeQL alerts returned by the GitHub API. |")

    lines.extend(["", "## Gate result", ""])
    if errors:
        lines.append("**FAIL — unresolved alerts or invalid risk documentation.**")
        lines.extend([f"- {clean(error)}" for error in errors])
    elif rows:
        lines.append("**PASS — every open CodeQL alert has a current, explicit risk acceptance.**")
    else:
        lines.append("**PASS — zero open CodeQL alerts returned for every explicitly queried repository branch and CodeQL analysis ref.**")

    if summary_path:
        summary_path.parent.mkdir(parents=True, exist_ok=True)
        summary_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    if output_path:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps({
            "repository": repo, "default_branch": default_branch, "branches": branches,
            "alert_query_scope": "explicit per-ref queries across every discovered branch and CodeQL analysis ref",
            "refs_queried": refs_queried,
            "unanalysed_branches": not_analyzed,
            "analyses_by_ref": analyses_by_ref, "open_codeql_alerts": rows,
            "severity_counts": {severity: counts[severity] for severity in SEVERITIES}, "errors": errors,
            "gate": "pass" if not errors else "fail",
        }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--triage", default="security/codeql-accepted-risks.json")
    parser.add_argument("--summary", default=os.environ.get("GITHUB_STEP_SUMMARY"))
    parser.add_argument("--output", default="")
    args = parser.parse_args()

    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if not token:
        raise RuntimeError("GITHUB_TOKEN or GH_TOKEN is required; refusing to report an empty inventory")
    if not args.repo or "/" not in args.repo:
        raise RuntimeError("Repository must be supplied as owner/name")

    api_url = os.environ.get("GITHUB_API_URL", "https://api.github.com")
    repo_path = "/repos/" + args.repo
    repo_data = api_get(api_url, token, repo_path)
    default_branch = str(repo_data.get("default_branch") or "")
    if not default_branch:
        raise RuntimeError("GitHub repository response did not include default_branch")

    branches_data = api_list(api_url, token, repo_path + "/branches")
    branches = sorted({str(item["name"]) for item in branches_data if item.get("name")})

    analyses = api_list(api_url, token, repo_path + "/code-scanning/analyses", {"tool_name": "CodeQL"})
    analyses = [
        item for item in analyses
        if str((item.get("tool") or {}).get("name") or item.get("tool_name") or "").casefold() == "codeql"
    ]
    analyses.sort(key=lambda item: str(item.get("created_at") or ""), reverse=True)
    analyses_by_ref: dict[str, dict[str, Any]] = {}
    for item in analyses:
        ref = str(item.get("ref") or "")
        if ref and ref not in analyses_by_ref:
            analyses_by_ref[ref] = item

    default_ref = f"refs/heads/{default_branch}"
    if default_ref not in analyses_by_ref:
        raise RuntimeError(
            f"No CodeQL analysis is recorded for the default branch {default_ref}; "
            "a zero-alert result would be misleading."
        )

    # GitHub defaults an unfiltered alert query to the default branch.
    # Explicitly query every repository branch plus every analysis ref
    # (including pull-request refs) to avoid omitting alerts from other refs.
    refs_to_scan = {f"refs/heads/{name}" for name in branches}
    refs_to_scan.update(analyses_by_ref)
    refs_to_scan.add(default_ref)
    alerts = fetch_all_open_alerts(api_url, token, repo_path, sorted(refs_to_scan))

    accepted_risks = load_triage(Path(args.triage))
    rows, errors = evaluate(alerts, accepted_risks, dt.date.today())
    summary_path = Path(args.summary) if args.summary else None
    output_path = Path(args.output) if args.output else None
    write_outputs(summary_path, output_path, args.repo, default_branch, branches,
                  analyses_by_ref, rows, errors)

    print(f"Default branch: {default_ref}")
    print(f"CodeQL analysis refs: {len(analyses_by_ref)}")
    refs_to_scan = {f"refs/heads/{name}" for name in branches} | set(analyses_by_ref) | {default_ref}
    print(f"Alert query scope: explicit per-ref queries ({len(refs_to_scan)} refs)")
    print(f"Open CodeQL alerts: {len(rows)}")
    for severity in SEVERITIES:
        print(f"{severity}: {sum(1 for row in rows if row['severity'] == severity)}")
    print(f"Unresolved triage errors: {len(errors)}")
    return 1 if errors else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except RuntimeError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(2)
