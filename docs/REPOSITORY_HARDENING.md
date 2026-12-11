# GTA GHIBLI — Public Repository and Website Security Record

**Updated:** 2026-12-11  
**Repository:** `dzdfast-art/GTA-GHIBLI`  
**Default branch:** `main`  
**Purpose:** an evidence ledger of implemented controls, confirmed risks, and verification gaps. This is not a penetration-test certificate.

## 1. Repository automation now present

- `.github/workflows/security-audit.yml`: Gitleaks scans pull-request changes and the full Git history.
- `.github/workflows/codeql.yml`: CodeQL `security-extended` analyzes Python and JavaScript/TypeScript. It does **not** analyze GDScript.
- `.github/workflows/workflow-security.yml`: zizmor audits GitHub Actions workflow definitions.
- `.github/dependabot.yml`: weekly update checks for GitHub Actions dependencies. This is not proof that Dependabot vulnerability alerts are enabled.
- `.github/workflows/godot-validation.yml`: Godot 4.7 import, parsing, privacy, regression and main-scene smoke tests.
- `.github/workflows/godot-web-preview.yml`: validates the root Godot Web Preview export, serves the browser voice redirect guard as a loose external asset, and tests the temporary export in Chromium. It does not publish the game.
- `.github/workflows/web-edition-ci.yml`: validates the separate Web Edition, exports it to the runner, and smoke-tests it in Chromium.
- `.github/workflows/publish-web-edition-pages.yml`: publishes the separate Web Edition to GitHub Pages after local browser acceptance. This is distinct from the Vercel `gta-ghibli-world` site.

### Forest ambience LFS publication boundary

The current `.github/workflows/build-forest-day-master-lfs.yml` has separate jobs. The generator is read-only, the publisher checks out the exact triggering SHA, refuses a stale run if `main` has advanced, validates only the expected WAV, and opens an automation-branch pull request. It does not push the generated file directly to `main`. Only the publishing job receives `contents: write` and `pull-requests: write`, with the write token injected only in the final publishing step.

## 2. Latest repository verification

The security-hardening change was merged through PR #140 as commit `bc763b2f7479b8675f26ec29bc3d5b0eff940292`. Its exact pre-merge head was `9e703f378942f872149e0c7681e188adde900f10`.

All applicable checks on that exact PR head completed successfully:

| Check | Run | Result |
|---|---:|---|
| Gitleaks changed-commit and full-history scan | [48804464724](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464724) | Success |
| CodeQL Python and JavaScript/TypeScript | [48804464852](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464852) | Both language jobs succeeded |
| GitHub Actions workflow security / zizmor | [48804464734](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464734) | Success |
| Godot validation | [48804464719](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464719) | 41/41 listed steps succeeded |
| Root Web Preview export and Chromium smoke test | [48804464830](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464830) | Success |
| Separate Web Edition export and Chromium smoke test | [48804464718](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48804464718) | Success |

### PR #145 — current comprehensive hardening branch

PR #145 is open as a draft, targets `main`, and has **not** been merged. Its head at this verification is `1fa755758721e36e59caf53ee4ed16a50e5bdfd3`. All six Actions runs associated with that exact PR head completed successfully:

| Check | Run | Result |
|---|---:|---|
| GitHub Actions security analysis | [48880854330](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854330) | Success |
| Fresh Web Edition CI | [48880854314](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854314) | Success |
| CodeQL source analysis | [48880854367](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854367) | Success |
| Godot validation | [48880854384](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854384) | Success |
| Root Web Preview validation | [48880854437](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854437) | Success |
| Secret scanning and full-history scan | [48880854354](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48880854354) | Success |

PR #145 adds a repository-specific GDScript security scanner and parser coverage, stronger voice MP3/cache validation, SHA-locked browser and Python dependencies, LFS source-to-pointer SHA-256 validation, nested archive secret scanning, low-severity zizmor reporting, CODEOWNERS, and separated GitHub Pages build/deploy/verify permissions. These are PR-branch changes only until a reviewed merge; they do not change `main`.

Interpretation limits: Gitleaks success means no matching credential pattern was reported in the scanned repository history; it does not prove that no external or unscanned credential exists. CodeQL success means analysis completed and results were uploaded; it does not prove zero alerts. The alert inventory was not available to this audit connection. Passing checks do not complete owner-only settings, live Vercel verification, penetration testing, release signing, or account audits.

## 3. GitHub repository settings — unresolved owner-level control

The last successful branch-settings inspection recorded `protected: false` and an empty rulesets array. A fresh read of the branch-protection endpoint in this session returned HTTP 403 (`Resource not accessible by integration`), so that setting could not be refreshed through the current connection. Treat the last observed `main` protection state as **unprotected until the owner verifies otherwise**.

PR #145 adds `.github/CODEOWNERS` for sensitive repository paths. CODEOWNERS alone does not enforce approval: a branch protection rule or ruleset must require CODEOWNER review before merge.

The connected GitHub integration can read repository metadata and checks but cannot administer branch protection/rulesets. It also cannot verify or change:
1. Required pull-request reviews, required status checks, conversation resolution, force-push restrictions and branch-deletion restrictions.
2. GitHub secret-scanning enablement and push protection.
3. Dependabot vulnerability-alert enablement and security-update settings.
4. Account 2FA/passkey, recovery methods, collaborator access, installed apps and fine-grained token scopes.
5. Account-wide Actions default permissions and allowed-action policy.
6. Private off-site backups of source artwork, editable documents and authorship evidence.

A successful Gitleaks workflow does not switch on GitHub's separate secret-scanning or push-protection products.

## 4. Vercel project — verified state and remaining gaps

Project: `gta-ghibli-world` (`prj_ovOlbFJ85xjhxOFXu0L6ub2N112L2`) in team `gta-974d`.

Confirmed project metadata:
- Production aliases include `gta-ghibli-world.vercel.app`.
- Latest inspected production deployment `dpl_6SaWQZ2X7tzKvErtmyCugZG1M9Mj` is `READY`.
- Vercel Authentication is enabled for Preview deployments; production is intended to remain public.
- The Vercel team Git-deployment context returned no linked Git projects.

### Critical source-of-truth gap

The deployment file listing contains:
- `src/api/game-asset.js`
- `src/index.html`
- `src/package.json`
- `src/vercel.json`

The deployment metadata labels commit `20406acaf606532902e1cf0db0d942aa93fd4372` on `main`, but the Git tree at that commit does not contain the listed `src/` application. The project also does not appear in the team's linked Git-project list. Therefore the Vercel application source-to-deployment chain is **not reproducible from the current Git repository**. The deployed API and HTML cannot yet receive the same review and scanning coverage as tracked source.

The inspected API handler reads `BLOB_READ_WRITE_TOKEN` server-side, uses a fixed asset allowlist, and accepts GET/HEAD/OPTIONS. The variable is assigned to Production, Preview and Development scopes; its secret value was not decrypted or exposed. Separate least-privilege token scoping has not been verified.

### Vercel edge controls — freshly read active firewall configuration

The active firewall configuration was successfully read for project `prj_ovOlbFJ85xjhxOFXu0L6ub2N112L2` on 2026-12-11:
- Firewall is enabled.
- Managed Bot Protection is active with action `challenge`.
- Two custom deny rules are active and valid: sensitive-file/VCS metadata discovery, and unsupported methods on `/api/game-asset` (the rule permits GET, HEAD and OPTIONS).
- CRS groups `gen`, `rce`, `sqli` and `xss` are active but their action is `log`; the other listed CRS groups are inactive.
- Team plan returned by Vercel is `hobby`.
- No custom rate-limit rule is confirmed by the active configuration read.

An attempted change of the `rce` CRS action from `log` to `deny` was rejected by Vercel with HTTP 402 `payment_required`: “OWASP Core Ruleset must be enabled to modify CRS rules.” The change was not applied. This must be resolved by the account owner in Vercel (plan/feature availability); do not claim CRS enforcement is active.

The older routing-transform record (HSTS, nosniff, frame, referrer and permissions policies, and removal of `Access-Control-Allow-Origin`) was not re-read in this operation. Current response headers, CSP and routing version therefore remain unverified.

### Live-site verification limitation

An automated request to `https://gta-ghibli-world.vercel.app/` returned HTTP 429 with `x-vercel-mitigated: challenge` and a Vercel Security Checkpoint page. This confirms that the automated request was challenged; it does **not** prove the site is down or that normal visitors cannot pass the challenge.

Because the external test did not reach the application response, this audit has not independently confirmed the public page's actual security headers, CSP, CORS behavior, asset-handler allowlists, TLS, cache behavior or browser gameplay. The deployed HTML has no confirmed strict CSP. Vercel runtime-error and Security Review findings endpoints were unavailable to this connection (403/404), so attack and vulnerability counts are unknown.

## 5. Remaining security work — ordered by impact

1. Protect `main` with a ruleset: require pull requests, status checks, conversation resolution, and block force-pushes and branch deletion.
2. Recover the deployed Vercel `src/` source into a reviewed Git branch, restore a reproducible project-to-repository link, then verify a deployment against an exact source commit. Do not create a replacement production project or change production aliases until the current application source and Blob configuration are understood.
3. Active Vercel firewall rules were re-read. The owner must resolve the OWASP Core Ruleset/plan requirement before managed CRS groups can be changed from Log to Deny; routing/header versions, environment-variable least privilege, domains and production response headers still need verification.
4. Complete a browser-level public-site acceptance test from a normal browser context, including homepage, direct asset requests, method/asset allowlists, response headers, CSP feasibility, CORS and caching.
5. Review the Vercel Security Review findings and runtime logs when access is available; counts are currently unknown.
6. Review GitHub secret scanning, push protection, Dependabot alerts, CodeQL alert triage, account MFA/passkeys, collaborators/apps/tokens, and Actions default permissions.
7. Add a scoped rate-limiting strategy only after measuring legitimate game-asset request patterns and checking Hobby-plan pricing/availability.
8. Perform an external security test and DNS/registrar review before claiming the public site has passed a security assessment.

## 6. Security claims boundary

The repository checks passing is evidence for the named checks and commit only. It is not a guarantee that the public website is free of vulnerabilities, that no attack occurred, that all Vercel findings are zero, or that public source/assets cannot be copied. This record must be refreshed whenever the deployment, source connection, repository settings or security findings change.
