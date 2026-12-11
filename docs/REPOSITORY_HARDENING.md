# GTA GHIBLI — Public Repository and Website Security Record

**Updated:** 2026-12-11  
**Repository:** `dzdfast-art/GTA-GHIBLI`  
**Default branch:** `main`  
**Purpose:** an evidence ledger of implemented controls, confirmed risks, and verification gaps. This is not a penetration-test certificate.

## 1. Repository automation now present

- `.github/workflows/security-audit.yml`: Gitleaks scans pull-request changes and the full Git history.
- `.github/workflows/codeql.yml`: CodeQL `security-extended` analyzes Python and JavaScript/TypeScript. It does **not** analyze GDScript.
- `.github/workflows/workflow-security.yml`: zizmor audits GitHub Actions workflow definitions.
- `.github/dependabot.yml`: weekly update checks for GitHub Actions, npm in `/src` and `/tools/browser-tests`, and pip in `/tools/audio`, each with a seven-day cooldown. This does not prove that Dependabot vulnerability alerts or security updates are enabled.
- `.github/workflows/godot-validation.yml`: Godot 4.7 import, parsing, privacy, regression and main-scene smoke tests.
- `.github/workflows/godot-web-preview.yml`: validates the root Godot Web Preview export, serves the browser voice redirect guard as a loose external asset, and tests the temporary export in Chromium. It does not publish the game.
- `.github/workflows/web-edition-ci.yml`: validates the separate Web Edition, exports it to the runner, and smoke-tests it in Chromium.
- `.github/workflows/publish-web-edition-pages.yml`: publishes the separate Web Edition to GitHub Pages after local browser acceptance. This is distinct from the Vercel `gta-ghibli-world` site.

### Forest ambience LFS publication boundary

The current `.github/workflows/build-forest-day-master-lfs.yml` has a read-only generation job and a tightly constrained publishing job. The generation job creates the expected WAV, checks its format/size, records a SHA-256 manifest and uploads the artifact. The publisher is restricted to a `push` event on `refs/heads/main`; pull-request runs exercise generation and skip publishing. The publisher now has a single project-owned Shell step (no third-party Actions in the write-capable job), downloads only this workflow run's artifact, checks the triggering SHA is still the current main head, revalidates WAV format/size and SHA-256, compares the expected hash with the Git LFS pointer, then pushes an automation branch and opens a review PR. It does not push the generated file directly to `main`. **Remaining boundary:** `contents: write` and `pull-requests: write` are still job-wide token permissions, not true step-scoped permissions. In the PR validation run, the generator succeeded and the privileged publisher was skipped as intended; the publish path itself has not yet been executed.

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

PR #145 is open as a draft, targets `main`, and has **not** been merged. The six checks below were successful on earlier code/documentation head `2da56509064d8b1819db51bc4e7fbf067efc87cc`; they are historical evidence and do not replace the newer validation:

| Check | Run | Result |
|---|---:|---|
| GitHub Actions security analysis | [48884073214](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073214) | Success |
| Fresh Web Edition CI | [48884073141](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073141) | Success |
| CodeQL source analysis | [48884073352](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073352) | Success |
| Godot validation | [48884073272](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073272) | Success |
| Root Web Preview validation | [48884073327](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073327) | Success |
| Secret scanning and full-history scan | [48884073453](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48884073453) | Success |

#### Latest code-head validation — `ac404ea97c459ae13748590ece3444ff84209d56`

| Check | Run | Result at last read |
|---|---:|---|
| GitHub Actions security analysis / zizmor | [48885550958](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550958) | Success |
| CodeQL source analysis | [48885550883](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550883) | Success |
| Fresh Web Edition CI | [48885550882](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550882) | Success |
| Godot validation | [48885550808](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550808) | In progress |
| Root Web Preview validation | [48885550880](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550880) | In progress |
| Gitleaks changed-commit, LFS and nested archive scan | [48885550862](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885550862) | In progress |
| LFS generation validation | [48885551021](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48885551021) | Success; publisher skipped because this was a PR event |

PR #145 adds a repository-specific GDScript security scanner and parser coverage, stronger voice MP3/cache validation, SHA-locked browser and Python dependencies, LFS source-to-pointer SHA-256 validation, nested archive secret scanning, low-severity zizmor reporting, CODEOWNERS, and separated GitHub Pages build/deploy/verify permissions. It now also contains the exact recovered `src/package.json` and `src/vercel.json` from the production deployment, plus npm Dependabot coverage for `/src` and `/tools/browser-tests`. These remain PR-branch changes only; they do not change `main`. The latest validation table is for the code head `ac404...`; later documentation-only commits are not covered by that run set.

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

The deployment file listing contains `src/api/game-asset.js`, `src/index.html`, `src/package.json`, `src/vercel.json`, and the generated `out/api/game-asset` Lambda. The deployment metadata labels commit `20406acaf606532902e1cf0db0d942aa93fd4372` on `main`, but the Git tree at that commit does not contain the listed `src/` application. The project also does not appear in the team's linked Git-project list (`linkedProjects: []`).

**Partial source recovery on PR #145:** the exact deployed `src/package.json` (which pins `@vercel/blob` to `2.9.0`) and `src/vercel.json` were retrieved by deployment file IDs and committed to the security branch. Their file contents match the Vercel deployment source. The deployed `src/index.html` and `src/api/game-asset.js` are larger; the Vercel file-content response truncated them (omitting 5,260 and 2,308 characters respectively). They have **not** been reconstructed or committed because doing so from incomplete content would be unsafe. No production deployment was made. Consequently the source-to-deployment chain remains **partially recovered but not reproducible**, and the API still cannot receive a complete source review.

The inspected API handler reads `BLOB_READ_WRITE_TOKEN` server-side, uses a fixed asset allowlist, and accepts GET/HEAD/OPTIONS. The variable is assigned to Production, Preview and Development scopes; its secret value was not decrypted or exposed. Separate least-privilege token scoping has not been verified.

### Vercel edge controls — freshly read active firewall configuration

The last successful active-firewall read for project `prj_ovOlbFJ85xjhxOFXu0L6ub2N112L2` on 2026-12-11 recorded:
- Firewall is enabled.
- Managed Bot Protection is active with action `challenge`.
- Two custom deny rules are active and valid: sensitive-file/VCS metadata discovery, and unsupported methods on `/api/game-asset` (the rule permits GET, HEAD and OPTIONS).
- CRS groups `gen`, `rce`, `sqli` and `xss` are active but their action is `log`; the other listed CRS groups are inactive.
- Team plan returned by Vercel is `hobby`.
- No custom rate-limit rule is confirmed by the active configuration read.

An attempted change of the `rce` CRS action from `log` to `deny` was rejected by Vercel with HTTP 402 `payment_required`: “OWASP Core Ruleset must be enabled to modify CRS rules.” The change was not applied. A newer active-config refresh in this pass returned HTTP 404 `not_found` (“Unable to find project”), so the historical snapshot is not proof that the settings are unchanged now. The owner must resolve the plan/feature requirement and verify the active configuration in the Vercel dashboard; do not claim managed CRS enforcement is active.

The older routing-transform record (HSTS, nosniff, frame, referrer and permissions policies, and removal of `Access-Control-Allow-Origin`) was not re-read in this operation. Current response headers, CSP and routing version therefore remain unverified.

### Live-site verification limitation

An automated request to `https://gta-ghibli-world.vercel.app/` returned HTTP 429 with `x-vercel-mitigated: challenge` and a Vercel Security Checkpoint page. This confirms that the automated request was challenged; it does **not** prove the site is down or that normal visitors cannot pass the challenge.

Because the external test did not reach the application response, this audit has not independently confirmed the public page's actual security headers, CSP, CORS behavior, asset-handler allowlists, TLS, cache behavior or browser gameplay. The deployed HTML has no confirmed strict CSP. Vercel runtime-error and Security Review findings endpoints were unavailable to this connection (403/404), so attack and vulnerability counts are unknown.

## 5. Remaining security work — ordered by impact

1. Protect `main` with a ruleset: require pull requests, status checks, conversation resolution, and block force-pushes and branch deletion.
2. Complete the Vercel source recovery: `src/package.json` and `src/vercel.json` are now restored on PR #145, but `src/index.html` and `src/api/game-asset.js` remain incomplete because the deployment API truncated their contents. Recover those two files from a complete authoritative source, then restore a reproducible project-to-repository link and verify a preview deployment against an exact commit. Do not create a replacement production project or change production aliases until the full application source and Blob configuration are understood.
3. Active Vercel firewall rules were re-read. The owner must resolve the OWASP Core Ruleset/plan requirement before managed CRS groups can be changed from Log to Deny; routing/header versions, environment-variable least privilege, domains and production response headers still need verification.
4. Complete a browser-level public-site acceptance test from a normal browser context, including homepage, direct asset requests, method/asset allowlists, response headers, CSP feasibility, CORS and caching.
5. Review the Vercel Security Review findings and runtime logs when access is available; counts are currently unknown.
6. Review GitHub secret scanning, push protection, Dependabot alerts, CodeQL alert triage, account MFA/passkeys, collaborators/apps/tokens, and Actions default permissions.
7. Add a scoped rate-limiting strategy only after measuring legitimate game-asset request patterns and checking Hobby-plan pricing/availability.
8. Perform an external security test and DNS/registrar review before claiming the public site has passed a security assessment.

## 6. Security claims boundary

The repository checks passing is evidence for the named checks and commit only. It is not a guarantee that the public website is free of vulnerabilities, that no attack occurred, that all Vercel findings are zero, or that public source/assets cannot be copied. This record must be refreshed whenever the deployment, source connection, repository settings or security findings change.
