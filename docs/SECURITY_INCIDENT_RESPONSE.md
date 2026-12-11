# GTA GHIBLI — Security Incident Response Runbook

This runbook defines the response process. It does not claim that backups, alerting,
or account-level controls have already been configured or tested.

## 1. Severity and escalation

- **Critical:** confirmed credential compromise, unauthorized production access,
  malicious release, or exposure of private user data. Start containment immediately.
- **High:** suspected privileged account compromise, repeatable server-side
  authorization bypass, or sustained production abuse.
- **Medium:** exploitable weakness with limited impact, repeated availability
  failures, or a security control that has silently stopped working.
- **Low:** hardening gap or expected client-side limitation without evidence of
  unauthorized access.

The repository owner is the incident coordinator. Record the incident start time
in UTC, reporter, affected services, observed indicators, and decision log.

## 2. Preserve evidence before destructive changes

1. Record affected deployment IDs, commit SHAs, workflow run URLs, timestamps,
   request IDs, relevant routes, and sanitized log excerpts.
2. Export relevant GitHub Actions, Vercel runtime, firewall, and deployment
   records where the account provides access.
3. Preserve original files and hashes. Do not put tokens, passwords, personal
   data, or unredacted secrets in public issues or commits.
4. Keep a copy of the original evidence in a private, access-controlled location.
   The existence of this runbook does not prove such a backup exists.

## 3. Containment

1. For a suspected credential leak, revoke or rotate the affected credential at
   its issuing provider. Never paste the value into an issue, log, or chat.
2. For a malicious repository change, stop affected automation, preserve the
   workflow run and commit evidence, and prepare a reviewed revert or patch on a
   separate branch. Do not force-push or rewrite Git history.
3. For suspected production abuse, preserve request evidence and use the
   provider's approved firewall/rate controls. Do not change production settings
   until the owner has reviewed impact and approved the action.
4. If a deployment is unsafe, the owner should select a known-good deployment
   for rollback after verifying its source, secrets, and data dependencies.

## 4. Eradication and recovery

1. Identify the root cause and every affected secret, commit, deployment, and
   environment.
2. Patch on a new branch; add a regression test; run Gitleaks, CodeQL where
   supported, workflow security checks, Godot validation, and applicable Web/API
   acceptance tests.
3. Review the PR independently. Merge and production deploy only through the
   repository's approved process.
4. Verify service health, asset delivery, security headers, and logs after
   recovery. Record exact deployment and commit identifiers.

## 5. Post-incident review

Within a reasonable review window, record root cause, impact, detection delay,
containment steps, lessons, required control changes, and owners. Track each
action to closure with evidence.

## 6. Required operational prerequisites (not yet asserted as configured)

- Private off-site backup of source, artwork, editable documents, and authorship
  evidence.
- Encrypted backup of release signing material with restricted access.
- Tested restore procedure with recovery-time and recovery-point observations.
- Defined log retention, alert routing, and access review cadence.
- Private vulnerability reporting channel and tested notification path.

These prerequisites must be independently configured and tested before they can
be marked complete.
