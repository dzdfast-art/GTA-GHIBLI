# GTA GHIBLI — Security Hardening Record

**Scope:** repository automation and the browser-delivered game source. This document records implemented controls and boundaries; it is not a penetration-test certificate.

## Implemented controls

- Gitleaks scans changed commits and the full Git history on pull requests, pushes to `main`, and a weekly schedule. Findings are redacted in logs.
- CodeQL analyzes JavaScript/TypeScript and Python with the `security-extended` query set. It does not analyze GDScript.
- Dependabot checks GitHub Actions dependencies weekly.
- GitHub Actions workflows are being audited by pinned zizmor tooling for workflow-specific risks.
- Godot validation uses an explicit read-only `contents: read` token, a pinned checkout action, and `persist-credentials: false`. Project-controlled GDScript/Python checks therefore do not inherit repository-write credentials.
- The forest-audio workflow separates untrusted project-code generation from the privileged publishing job. Generation is read-only; the publishing job only validates and commits the single expected LFS audio asset. The write token is injected only for the final push step.
- The Web project is built and tested on temporary GitHub-hosted runners. A passing CI build is not, by itself, a security assessment of a live Vercel deployment.

## Current web threat model

The Web Edition is a browser client. The repository does not document an account system, database, or game API for this delivery. The main relevant risks are malicious repository changes, compromised GitHub Actions or dependencies, injected web content, unsafe third-party assets, domain/account takeover, and denial-of-service traffic.

A public GitHub repository is readable and forkable by design. No client-side control can make its public source or public game assets secret. Do not put credentials, private signing material, player data, or server secrets in the repository or browser bundle.

## Controls that are not proven by this repository audit

- GitHub branch protection could not be read through the connected GitHub app. The repository rulesets API returned an empty list. This record does not claim that `main` is protected.
- Vercel project and deployment settings could not be read or changed: the connected Vercel API returned `403 Forbidden` for the project, deployments, and team detail endpoints. No Vercel security headers, firewall rules, deployment protection, or custom rate limits are claimed as configured.
- The connected Vercel identity reports the Hobby plan. Vercel documents that Standard Deployment Protection protects preview/deployment URLs but does not make production domains private on Hobby; public production access is expected for a public game site.
- No live penetration test, authenticated origin scan, credential-rotation audit, DNS registrar audit, or real-device browser test has been completed.
- GitHub security scanning of JavaScript/TypeScript and Python is not static analysis of Godot GDScript or third-party runtime assets.

## Required account-level actions

1. In GitHub repository Settings, create an active ruleset for `main`: require pull requests, require the Godot validation, Web validation, secret scanning, CodeQL, and workflow-security checks; block force pushes and branch deletion; require the branch to be up to date before merging. Confirm that the selected check names match the actual checks produced by the latest successful run.
2. Set Actions default workflow permissions to read-only and restrict allowed actions to verified actions. Prefer full 40-character commit SHA pins for every third-party action.
3. In Vercel, verify the project is the intended `gta-ghibli-world` project, enable Standard Deployment Protection for previews, review custom domains and DNS, and configure security headers and firewall/rate-limit rules where supported. Keep production public only if the game is intended to be public.
4. Enable and test GitHub private vulnerability reporting, rotate any credential that has ever appeared in Git history or logs, and review recent account sign-in/session activity.
5. Before any real public release, run an external security test against the actual deployed domain and verify the response headers, TLS, caching, and asset origins.

## Security status wording

A green workflow means that the named automated checks passed. It does not mean the website is impossible to hack. Security claims must name the tested component, date, commit, and result.
