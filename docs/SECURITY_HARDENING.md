# GTA GHIBLI — Security Hardening Record

**Updated:** 2026-12-11  
**Scope:** repository automation, Vercel project protection, and the browser-delivered game source. This is an evidence ledger, not a penetration-test certificate.

## GitHub repository and CI controls

- Gitleaks scans changed commits and the full Git history on pull requests, pushes to `main`, and a weekly schedule. Findings are redacted in logs.
- CodeQL analyzes JavaScript/TypeScript and Python with the `security-extended` query set. It does not analyze GDScript.
- Dependabot checks GitHub Actions dependencies weekly.
- GitHub Actions workflows are audited by pinned zizmor tooling for workflow-specific risks.
- Godot validation uses an explicit read-only `contents: read` token, pinned actions, and `persist-credentials: false`. Project-controlled GDScript/Python checks do not inherit repository-write credentials.
- The forest-audio workflow separates project-code generation from the privileged publishing job. Generation is read-only; the publisher checks out the exact triggering SHA, rejects stale runs, validates only the expected LFS WAV file, and opens an automation-branch pull request instead of pushing directly to `main`. The write token is injected only for the final branch-push/PR-creation step.
- Security hardening changes are tracked in PR #140 on branch `security/harden-ci-and-site-2026-12-10`. Check the pull request for its live merge state and the exact commit incorporated into `main`.
- The latest verification at the security/code head and the subsequent documentation-only head is recorded below. PR-only required checks are configured to report on every pull request; the workflows may now run the full validation suites for documentation-only changes as well.
- A passing CI build or workflow audit does not, by itself, certify a live website as secure.

## Current web threat model

The Web Edition is a browser client. The inspected Vercel deployment includes a server-side `/api/game-asset` handler that reads `BLOB_READ_WRITE_TOKEN` from a server environment variable and serves an allowlist of game assets. The inspected handler prefix shows GET/HEAD/OPTIONS method handling, a fixed asset-name allowlist, `Cache-Control: private, no-store`, and `X-Content-Type-Options: nosniff`. Its response also sets wildcard CORS. Game asset files are intended to be public; wildcard CORS is not proof that the private Blob token is exposed, but it permits cross-origin asset requests and can facilitate hotlinking and bandwidth use.

A public GitHub repository is readable and forkable by design. No client-side control can make its public source or public game assets secret. Do not put credentials, private signing material, player data, or server secrets in the repository or browser bundle.

## Verified Vercel configuration — 2026-12-10

Project: `gta-ghibli-world` (`prj_ovOlbFJ85xjhxOFXu0L6ub2N112L`) in team `gta-974d`.

- The production domain `gta-ghibli-world.vercel.app` is verified and remains attached to the project.
- Before this audit, Vercel Authentication was configured for `all` deployment targets, which also protected production. This was changed to `preview` only. A subsequent project read confirmed `ssoProtection.enabled = true` and `deploymentType = preview`. Production remains intended to be publicly reachable; preview deployments remain Vercel-authenticated.
- Vercel Firewall is enabled.
- Managed Bot Protection is active with action `challenge`.
- The active firewall configuration has generic (`gen`), remote-code-execution (`rce`), SQL-injection (`sqli`), and cross-site-scripting (`xss`) CRS checks set to `log`. Therefore these checks record matching traffic but do not currently block it.
- An attempt to switch CRS protections to deny was rejected by Vercel with `402 payment_required`: the OWASP Core Ruleset must be enabled to modify CRS rules. No paid upgrade was purchased and no CRS configuration was changed. On Hobby, Vercel lists the managed OWASP Core Ruleset as unavailable; do not claim that these managed signatures block attacks.
- Vercel documents automatic platform-level DDoS mitigation on all plans. This platform control is active independently of project-specific custom rules; it does not guarantee that no attack can affect the site.
- At the initial 2026-12-10 firewall inspection, the project had no custom firewall rules or IP block entries. The 2026-12-11 update below adds two targeted deny rules. No custom rate-limit rule has been installed.
- The latest Vercel production deployment is `READY`, alias `gta-ghibli-world.vercel.app`, but it records Git metadata for commit `20406acaf606532902e1cf0db0d942aa93fd4372`.
- The current team Git deployment context returned no linked Git projects. The Vercel deployment file listing shows `src/api/game-asset.js`, `src/index.html`, `src/package.json`, and `src/vercel.json`, but those `src/` files are not present in the GitHub repository's `main` at the inspected paths. The Vercel project is therefore not proven to be continuously deployed from the current GitHub source. This is a material source-of-truth and auditability gap: changes in GitHub do not automatically prove that the Vercel backend has been updated.
- Vercel runtime error/log endpoints returned `403` to the connected integration, so this audit could not inspect production attack traffic or application error telemetry.
- The deployed `src/vercel.json` listing was inspected; it contains the function duration and asset rewrites. It contains no CSP directive. A Vercel project-level routing transform was added on 2026-12-11 for baseline headers, but a live external response-header/TLS/cache/origin acceptance test remains incomplete.
- No live penetration test, authenticated origin scan, DNS registrar audit, or real-device browser security test has been completed.

## Required owner/account actions

1. In GitHub repository Settings, create an active ruleset for `main`: require pull requests, at least one approval if a second trusted reviewer is available, require these exact status checks: Import, parse, privacy-audit, and smoke-test; Import, export and locally smoke-test (no public artifact); Godot 4.7 Web export and Chromium validation (runner only); Run Gitleaks against changed commits and scheduled repository history; Analyze python; Analyze javascript-typescript; and Audit GitHub Actions workflows; require conversation resolution and an up-to-date branch; block force pushes and branch deletion. The selected required workflows now report their PR status on every PR, including documentation-only changes (the pull_request path filters were removed). Direct GitHub branch metadata on 2026-12-11 returned `protected: false` for `main`, and the repository rulesets endpoint returned an empty array. This is direct evidence that `main` is currently unprotected. The classic branch-protection detail endpoint returned 403 to the connected integration, and the integration cannot create or update branch rulesets; the repository owner must enable the protection rules in GitHub Settings.
2. Set GitHub Actions default workflow permissions to read-only and restrict allowed actions to verified actions. Prefer full 40-character commit SHA pins for every third-party action. The account-wide defaults were not changed by this PR.
3. Recover the full source for the deployed Vercel `src/` application and add it to a reviewed Git branch/repository; connect the Vercel project to the correct GitHub repository and verify that future deployments identify the exact source commit. Until then, the deployed API handler cannot receive the same repository review, CodeQL, or Gitleaks coverage as GitHub source.
4. For the public game, keep Vercel Authentication on previews only and production public. Review custom domains/DNS, add suitable response security headers (CSP, HSTS, frame/content-type/referrer protections) in the tracked Vercel source, and consider custom WAF rules that target confirmed malicious traffic. Start any new custom rules in log mode, inspect real traffic, then move only validated malicious patterns to Challenge or Deny. Check pricing before enabling usage-priced options.
5. Enable and test GitHub private vulnerability reporting, rotate any credential that has ever appeared in Git history or logs, and review recent account sign-in/session activity.
6. Before a public security claim, run an external test against the actual deployed domain and verify response headers, TLS, caching, asset origins, method allowlists, asset allowlists, and rate limits.

## Security status wording

A green workflow means that the named automated checks passed. It does not mean the website is impossible to hack or that no attack occurred. Security claims must name the tested component, date, commit, configuration, and result.


## Security changes applied and verified — 2026-12-11

### Vercel project access

- The project was re-read using the owning team slug `gta-974d`; project access is working through that scope.
- Production domain `gta-ghibli-world.vercel.app` is verified and attached.
- `ssoProtection.enabled=true` with `deploymentType=preview` is now confirmed. Preview deployments require Vercel Authentication; production custom domain remains public as intended for the browser game.
- Latest observed production deployment remains `READY`: `dpl_6SaWQZ2X7tzKvErtmyCugZG1M9Mj`. Its reported Git metadata is `main` at `20406acaf606532902e1cf0db0d942aa93fd4372`.

### Vercel Firewall

The active firewall was re-read after the changes. Firewall is enabled, managed Bot Protection remains active with action `challenge`, and the following two project-level custom rules are active, valid, and configured to deny:

1. `deny-sensitive-file-discovery` — rule ID `rule_deny_sensitive_file_discovery_NLfb5J`. Denies requests for common secret/configuration and source-control discovery paths such as `.env`, `.git`, `.svn`, `.hg`, `.htaccess`, `.npmrc`, and `wp-config.php`.
2. `deny-unsupported-game-asset-methods` — rule ID `rule_deny_unsupported_game_asset_methods_0Ag6bA`. On `/api/game-asset`, denies methods other than GET, HEAD, and OPTIONS, matching the deployed handler's method allowlist.

The active configuration returned `valid=true`, `active=true`, and no validation errors for both rules. This is evidence of configured edge rules, not a penetration-test result.

The managed CRS rules `gen`, `rce`, `sqli`, and `xss` remain in `log` mode. The Vercel Hobby plan did not expose the managed OWASP Core Ruleset for blocking, and no paid plan or add-on was purchased. No rate-limit rule was enabled; request-based pricing and the effect on legitimate gameplay traffic need explicit review before adopting one.

### Project-level browser response headers

A project-level routing transform was staged, inspected, and promoted to production. The active version is `d654f8b2-459f-49c9-a1e8-6300d42ece25`; Vercel reports it as `isLive=true`, the route as `staged=false`, and the project has one active routing rule.

The rule applies:
- `Strict-Transport-Security: max-age=31536000`
- `X-Content-Type-Options: nosniff`
- `X-Frame-Options: DENY`
- `Referrer-Policy: strict-origin-when-cross-origin`
- `Permissions-Policy: camera=(), microphone=(), geolocation=()`
- `Cross-Origin-Resource-Policy: same-origin`
- `X-Permitted-Cross-Domain-Policies: none`

It also deletes the response header `Access-Control-Allow-Origin` so the deployed same-origin game asset endpoint no longer intentionally advertises wildcard CORS. The rule uses `continue: true` and does not replace the underlying game route.

**External verification limitation:** the Vercel URL fetch during this audit returned HTTP 429 with a Vercel Security Checkpoint page. Therefore the control-plane record confirms that the routing version is live, but the actual public HTTP response headers have not yet been independently captured and verified. Do not treat the 429 checkpoint response as proof that the game is down or proof that an attacker is present.

### Deployed Vercel source and secret boundaries

- The latest deployment's file listing contains `src/api/game-asset.js`, `src/index.html`, `src/package.json`, and `src/vercel.json`.
- These `src/` application files are not present at the same paths in the inspected GitHub `main`. The deployment metadata points to a Git commit, but the source-to-deployment chain is not fully reproducible from the current repository tree. This remains a high-priority auditability gap.
- The deployed handler reads `BLOB_READ_WRITE_TOKEN` from a server-side environment variable, uses a fixed asset-name allowlist, and rejects methods other than GET/HEAD/OPTIONS. Vercel environment metadata confirms that the variable is assigned to Production, Preview, and Development. It was inspected with decryption disabled; its secret value was not decrypted, copied, or exposed.
- The deployed handler's source snippet showed wildcard CORS; the project-level live routing transform above now removes the `Access-Control-Allow-Origin` response header. An external response check remains pending.
- No strict Content Security Policy was applied. The complete deployed HTML/runtime and its exact WebAssembly/worker loading requirements must be reviewed and tested before setting CSP, to avoid breaking the game.
- Vercel active attack status, Security Review findings, and runtime telemetry were not accessible to the integration (403). Their counts/status remain unknown; no claim is made that there are zero attacks or zero Vercel findings.

## Updated repository and account verification boundaries — 2026-12-11

- On current PR #140 head `5c48cdef7c7e5864cf12218e11c92cecd68fec88`, the latest security and code checks passed: Gitleaks run `48771558445`, CodeQL run `48771558442`, GitHub Actions security analysis/zizmor run `48771558456`, and Godot validation run `48771558471`. Gitleaks examined 2,328 commits and about 1.08 GB of Git history and reported no leaks. Zizmor reported `No findings to report` (5 ignored and 21 suppressed at the configured high-severity/high-confidence thresholds). CodeQL completed Python and JavaScript/TypeScript analysis and uploaded SARIF results; CodeQL does not analyze GDScript and a successful analysis run does not prove there are zero alerts. Godot validation completed 41/41 steps, including the voice metadata regression test and main-scene runtime smoke test. Web validation run `48771558448` completed successfully (8/8 steps): it imported the standalone Web project, exported HTML/JavaScript/WebAssembly/PCK to the ephemeral runner, then ran Chromium. The log recorded one focused canvas at 1280×720 and `pageErrors: []`. No game files were uploaded or publicly deployed by this validation run.
- A direct `GET /branches/main` returned `protected: false`; the repository rulesets query returned an empty array. The classic branch-protection detail endpoint returned 403 to the integration, but the branch metadata flag establishes that `main` is currently unprotected. The connected integration cannot administer rulesets, so the owner must enable branch protection.
- The integration could not inspect GitHub code-scanning alert inventory, Dependabot alert inventory, secret-scanning enablement, push-protection state, account two-factor authentication/passkey, or account-wide Actions default permissions.
- The integration could not verify recent account sessions, collaborator/App/token review, private vulnerability reporting settings, or off-site backup status.
- The external Vercel URL fetch returned 429 Security Checkpoint during this audit, so the public web headers, CSP behavior, actual browser game loading, and end-to-end same-origin asset behavior have not passed live acceptance yet.

## Official product limitations

- Vercel Firewall's managed OWASP ruleset is unavailable on the current Hobby plan; no subscription or paid security option was enabled.
- Custom project firewall rules and routing transforms are configured above, but they do not replace source-code review, patching, rate limiting, monitoring, account MFA, or external security testing.
- Public repository source and client-side Web assets remain inspectable and copyable by design. Security hardening cannot make public source secret or promise immunity from hacking.


## GDScript external-audio and local-cache safeguards — 2026-12-11

Two existing HTTPRequest-based dialogue systems were hardened:

- `scripts/characters/mira_npc.gd` and `scripts/characters/world_npc_actor.gd` now accept remote voice URLs only when they begin with the approved HTTPS origin `https://resource2.heygen.ai/`; URL userinfo and newline/carriage-return characters are rejected.
- Both HTTPRequest instances disable redirects and impose a 2 MiB response limit. This prevents redirect-following to an unapproved host and bounds the downloaded payload size.
- The callback validates HTTP success, an approved MP3-related content type, payload size and an MP3 ID3/MPEG-frame signature before writing any downloaded bytes to the local cache.
- The world NPC cache path now requires character and line identifiers to be valid identifiers of at most 64 characters; it rejects unsafe identifiers rather than using them in a filesystem path.
- `tests/voice_performance_data_test.gd` now checks the full character dialogue registry and Mira greeting for safe cache IDs and approved HTTPS audio URLs. The latest Godot validation passed this regression test.

These are client-side defense-in-depth checks. They do not guarantee that the third-party voice provider is available or trustworthy, do not hide the player's IP from that provider when remote audio is requested, and do not replace bundling reviewed audio locally. A future no-third-party-request policy should package approved audio locally and remove runtime remote voice downloads.


## Required-check and LFS publication safeguards — 2026-12-11

- `.github/workflows/workflow-security.yml`, `.github/workflows/godot-validation.yml`, and `.github/workflows/web-edition-ci.yml` no longer use workflow-level path filters for pull requests. Each now emits a check result for every PR targeting `main`, preventing documentation-only changes from leaving required check contexts pending.
- The forest ambience workflow now checks out `github.sha`, the exact commit that generated the WAV. Before publishing, it compares that SHA with the current `main` head. If `main` has advanced, the stale run exits without publishing.
- A fresh WAV update is committed on a unique `automation/forest-audio-lfs-<run-id>-<attempt>` branch and opened as a pull request. The workflow no longer pushes directly to `main`; normal branch protection and PR checks can be applied to the generated asset update.
- The generator job remains read-only. The publisher job alone has `contents: write` and `pull-requests: write`; the token is injected only in the final branch-push/PR-creation step.



## Latest PR-head verification — 2026-12-11

The PR branch head inspected immediately before this documentation refresh was `743076a07f0f986e832a2c7749498d7da341b9f7`. All six associated GitHub Actions runs completed successfully:

| Check | Run | Result |
|---|---:|---|
| Gitleaks changed-commit and history scan | [48775028138](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028138) | Success; log reports no leaks found |
| CodeQL Python and JavaScript/TypeScript | [48775028156](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028156) | Both language jobs succeeded; GDScript is not analyzed |
| GitHub Actions workflow security (zizmor) | [48775028169](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028169) | Success; no findings at configured high-severity/high-confidence thresholds (5 ignored and 21 suppressed) |
| Godot validation | [48775028218](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028218) | All 41 listed job steps succeeded, including OBJ budget, import, script parsing, regression tests and main-scene smoke test |
| Web Edition CI | [48775028148](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028148) | Success |
| Web Preview Chromium validation | [48775028162](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48775028162) | Success; temporary export and local Chromium/WebGL2 smoke test passed; no public game artifact was uploaded |

These are CI results for the named commit and checks only. They do not establish physical-phone acceptance, public Vercel end-to-end loading, zero CodeQL alerts, account-level MFA, branch protection, or completion of an external penetration test. The Vercel production configuration is separately documented above and was re-read through the owning team scope on 2026-12-11.


## Review follow-up — 2026-12-11

Three current inline review findings on PR #140 were verified and addressed in the security branch:
- A shared GDScript voice URL validator now rejects actual LF/CR/tab characters, whitespace, backslashes, user-info, wrong hosts, and percent-encoded CR/LF. The voice-data regression test includes runtime strings containing actual newline and carriage-return characters.
 - Godot 4.7 Web's fetch transport calls browser fetch(url, init) without a redirect option. The root Web Preview export now uses `tools/export_web_preview.sh` to produce the game files and stage the approved voice guard as a loose browser-served file at the exact URL referenced by `html/head_include`. A Node mock test checks that the wrapper sets `redirect: "error"` for the approved voice prefix and preserves options for unrelated downloads. The Chromium test verifies the guard flag after DOM content loads, simulates an approved-host HTTP 302 and confirms the redirected target receives no request, then verifies that a direct approved-host HTTP 200 response remains usable. These browser checks exercise controlled local routes, not the live HeyGen service.
- The LFS automation PR body no longer contains Markdown backticks in its unquoted heredoc, preventing accidental shell command substitution while retaining GITHUB_SHA expansion.

These changes have been committed to the security branch only. Required CI and a fresh automated review must pass before this PR is merge-ready.
