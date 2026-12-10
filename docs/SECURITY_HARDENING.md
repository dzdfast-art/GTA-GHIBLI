# GTA GHIBLI — Security Hardening Record

**Updated:** 2026-12-10  
**Scope:** repository automation, Vercel project protection, and the browser-delivered game source. This is an evidence ledger, not a penetration-test certificate.

## GitHub repository and CI controls

- Gitleaks scans changed commits and the full Git history on pull requests, pushes to `main`, and a weekly schedule. Findings are redacted in logs.
- CodeQL analyzes JavaScript/TypeScript and Python with the `security-extended` query set. It does not analyze GDScript.
- Dependabot checks GitHub Actions dependencies weekly.
- GitHub Actions workflows are audited by pinned zizmor tooling for workflow-specific risks.
- Godot validation uses an explicit read-only `contents: read` token, pinned actions, and `persist-credentials: false`. Project-controlled GDScript/Python checks do not inherit repository-write credentials.
- The forest-audio workflow separates project-code generation from the privileged publishing job. Generation is read-only; the publishing job only validates and commits the single expected LFS WAV file. The write token is injected only for the final push step.
- Security hardening changes are proposed in PR #140 on branch `security/harden-ci-and-site-2026-12-10`. PR #140 is open and unmerged; these changes are not yet part of `main`.
- Latest tested PR #140 head: `5b40dbe33242e73c3e1f695340e0db69b398d5cb`. Zizmor, Gitleaks, CodeQL (Python and JavaScript/TypeScript), and Godot validation passed on this head. Gitleaks scanned 2,318 commits and about 1.08 GB of Git history with no leaks found. The Godot main-scene smoke test also passed.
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
- The project has no custom firewall rules or IP block entries in the active config returned by Vercel. No custom rate-limit rule was installed.
- The latest Vercel production deployment is `READY`, alias `gta-ghibli-world.vercel.app`, but it records Git metadata for commit `20406acaf606532902e1cf0db0d942aa93fd4372`.
- The current team Git deployment context returned no linked Git projects. The Vercel deployment file listing shows `src/api/game-asset.js`, `src/index.html`, `src/package.json`, and `src/vercel.json`, but those `src/` files are not present in the GitHub repository's `main` at the inspected paths. The Vercel project is therefore not proven to be continuously deployed from the current GitHub source. This is a material source-of-truth and auditability gap: changes in GitHub do not automatically prove that the Vercel backend has been updated.
- Vercel runtime error/log endpoints returned `403` to the connected integration, so this audit could not inspect production attack traffic or application error telemetry.
- The deployed `src/vercel.json` listing was inspected; it contains the function duration and asset rewrites. No response-header policy/CSP was found in that inspected file. No complete live response-header, TLS, cache, or origin security test was performed.
- No live penetration test, authenticated origin scan, DNS registrar audit, or real-device browser security test has been completed.

## Required owner/account actions

1. In GitHub repository Settings, create an active ruleset for `main`: require pull requests, require the Godot validation, Web validation, Gitleaks, CodeQL, and workflow-security checks; block force pushes and branch deletion; require the branch to be up to date before merging. The connected GitHub app could not verify the branch ruleset; the repository rulesets API returned an empty list. This record does not claim that `main` is currently protected.
2. Set GitHub Actions default workflow permissions to read-only and restrict allowed actions to verified actions. Prefer full 40-character commit SHA pins for every third-party action. The account-wide defaults were not changed by this PR.
3. Recover the full source for the deployed Vercel `src/` application and add it to a reviewed Git branch/repository; connect the Vercel project to the correct GitHub repository and verify that future deployments identify the exact source commit. Until then, the deployed API handler cannot receive the same repository review, CodeQL, or Gitleaks coverage as GitHub source.
4. For the public game, keep Vercel Authentication on previews only and production public. Review custom domains/DNS, add suitable response security headers (CSP, HSTS, frame/content-type/referrer protections) in the tracked Vercel source, and consider custom WAF rules that target confirmed malicious traffic. Start any new custom rules in log mode, inspect real traffic, then move only validated malicious patterns to Challenge or Deny. Check pricing before enabling usage-priced options.
5. Enable and test GitHub private vulnerability reporting, rotate any credential that has ever appeared in Git history or logs, and review recent account sign-in/session activity.
6. Before a public security claim, run an external test against the actual deployed domain and verify response headers, TLS, caching, asset origins, method allowlists, asset allowlists, and rate limits.

## Security status wording

A green workflow means that the named automated checks passed. It does not mean the website is impossible to hack or that no attack occurred. Security claims must name the tested component, date, commit, configuration, and result.
