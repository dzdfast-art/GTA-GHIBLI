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

The latest readable repository rulesets request returned an empty array (`[]`). The branch-protection detail endpoint returned HTTP 403 (`Resource not accessible by integration`); the last successful branch metadata/settings read recorded `main.protected=false`. Treat `main` as **unprotected** until the owner verifies and enables a protection ruleset in GitHub Settings. The connected GitHub integration exposes no write operation for rulesets/branch protection.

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

An attempted change of the `rce` CRS action from `log` to `deny` was rejected by Vercel with HTTP 402 `payment_required`: “OWASP Core Ruleset must be enabled to modify CRS rules.” The change was not applied. The active firewall was re-read successfully with the correct project ID and owning team in this pass. It still shows Firewall enabled, Bot Protection `challenge`, two valid custom deny rules, and `gen`, `rce`, `sqli`, `xss` CRS groups active in `log` mode. The previous `rce: deny` change was rejected with HTTP 402 `payment_required`; no firewall setting was changed. Do not claim managed CRS enforcement is active.

The active production routing version was re-read successfully. Its live rule applies HSTS, `nosniff`, `X-Frame-Options: DENY`, strict Referrer-Policy, Permissions-Policy disabling camera/microphone/geolocation, `Cross-Origin-Resource-Policy: same-origin`, `X-Permitted-Cross-Domain-Policies: none`, and removes `Access-Control-Allow-Origin`. CSP is still absent from the live version. A separate CSP `Content-Security-Policy-Report-Only` candidate was staged as version `e0cee805-35ad-4c2e-84c1-8666b917553b` for compatibility review; it is **not live and has not been promoted**.

### Live-site verification limitation

An automated request to `https://gta-ghibli-world.vercel.app/` returned HTTP 429 with `x-vercel-mitigated: challenge` and a Vercel Security Checkpoint page. This confirms that the automated request was challenged; it does **not** prove the site is down or that normal visitors cannot pass the challenge.

Because the external test did not reach the application response, this audit has not independently confirmed the public page's actual security headers, CSP, CORS behavior, asset-handler allowlists, TLS, cache behavior or browser gameplay. The deployed HTML has no confirmed strict CSP. Vercel Security Review findings still return 404 to the connected integration, so their inventory remains unknown. Runtime error aggregation is now readable: one group reports `Vercel Blob: Failed to fetch blob: 429 Too Many Requests`, with 24 events affecting 4 users on `/api/game-asset` between 2026-12-09 15:25:27 UTC and 2026-12-11 18:50:29 UTC. This proves repeated upstream Blob 429 errors, not an attack. The encrypted `BLOB_READ_WRITE_TOKEN` metadata confirms the variable is targeted to Production, Preview and Development; its value was not decrypted or changed.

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


## 7. Follow-up remediation — first audit list, 2026-12-11

The following additional changes have been committed to the same draft PR #145 branch. They are not in `main` until reviewed and merged.

- Added `tools/security/audit_starter_pack.py` and wired it into `.github/workflows/security-audit.yml`. It inspects `GTA_GHIBLI_Starter_Pack.zip` in memory (no path extraction), enforces archive/member/total-size and compression-ratio limits, checks paths, duplicate names, encrypted entries, symlinks, sensitive filenames, likely secret markers, debug/VCS artifacts and nested archives, validates member CRCs during bounded reads, and outputs per-file SHA-256 evidence. This is a targeted pattern/integrity audit; it is not a guarantee that every possible secret or proprietary file type can be detected.
- The Root Web Preview Chromium test now enforces an outbound-origin allowlist while exercising the game: same-origin local resources and `https://resource2.heygen.ai` are permitted, and unexpected HTTP(S) origins are aborted and fail the test. Browser tests use controlled local responses for HeyGen; they do not prove the real provider's availability or privacy practices.
- Remote voice downloads now require player opt-in. `scripts/systems/remote_voice_preferences.gd` defaults to disabled; both voice clients check this preference before making a remote HTTP request. The in-game Settings screen adds a bilingual disclosure that the HeyGen request can expose the player's IP address and ordinary request metadata, and states that this feature does not upload photos, contacts, messages or microphone recordings. Local bundled/cache audio remains available without enabling remote downloads. A Godot regression test checks the default-off state, disclosure text, opt-in persistence and opt-out persistence.
- A CSP `Content-Security-Policy-Report-Only` candidate is staged in Vercel routing version `e0cee805-35ad-4c2e-84c1-8666b917553b`. It is not the live production version and has not been promoted. The CSP candidate must be tested against a normal browser session and the actual Godot Web runtime before enforcement.
- The active live Vercel routing version is `d654f8b2-459f-49c9-a1e8-6300d42ece25`. It currently applies the previously listed security headers and removes wildcard CORS, but it has no CSP header. Effective public response behavior remains subject to normal-browser acceptance, which the automated Vercel challenge has prevented.
- The Vercel project has one recorded runtime error cluster: 24 Blob 429 errors affecting 4 users on `/api/game-asset` in the last available seven-day aggregation window. No code-side retry/cache/rate limit can be safely implemented until the full deployed `src/api/game-asset.js` is recovered; its deployment-file API response remains truncated. Vercel WAF custom rate limiting may be metered and can affect legitimate game downloads, so no paid/request-metered rule was activated.
- The encrypted `BLOB_READ_WRITE_TOKEN` variable metadata still lists Production, Preview and Development. The credential was not decrypted, displayed, rotated or edited. Least-privilege scope and OIDC migration need the complete API source and a reviewed environment-specific migration plan.
- Project domain metadata confirms the Vercel-provided `gta-ghibli-world.vercel.app` domain is verified and its DNS configuration is not marked misconfigured. DNSSEC is disabled for this Vercel-managed subdomain; registrar ownership and browser-observed TLS/headers are not verified through this metadata call.

### Remaining first-audit blockers

1. GitHub `main` protection, native Secret Scanning/Push Protection, CodeQL alert inventory, account MFA/passkeys, collaborator/token review, repository Actions defaults/allowlist, and private vulnerability reporting require owner-level GitHub settings access. This integration cannot administer branch protection/rulesets.
2. Exact Vercel source recovery remains incomplete: `src/index.html` and `src/api/game-asset.js` are truncated by the deployment source API. Do not reconstruct them from fragments or deploy a replacement.
3. Blob 429 runtime errors need a complete API source review and an observed legitimate traffic pattern before cache/backoff/rate-limit changes.
4. Vercel managed CRS controls remain Log-only on the current Hobby plan; the attempted Deny change returned 402. No paid plan or firewall change was applied.
5. Production normal-browser acceptance, effective response headers/CSP, actual TLS/browser gameplay, and Vercel Security Review finding inventory remain unverified/unavailable.
6. Final Android APK/AAB merged-manifest inspection and a signed release workflow remain unavailable because no production release artifact/keystore was supplied or verified.
7. Local save tampering and public client asset extraction are architectural limits while the game is client-side and assets are public; there is no verified server-authoritative account/economy feature to secure.
8. Independent penetration testing, off-site private backups, a restore exercise, and an incident-response/log-retention process remain outstanding. No backup destination was available in this task, so no private off-site copy or restore was fabricated.

