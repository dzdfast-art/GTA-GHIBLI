# GTA GHIBLI — Public Repository Hardening

This plan keeps the repository **Public** so the connected development workflow can continue. It reduces accidental damage and secret exposure; it cannot stop people from viewing or forking public source code.

## Protections added in the repository

- `COPYRIGHT.md`: project rights notice and public-repository limitations.
- `docs/OWNERSHIP_AND_ASSET_REGISTER.md`: provenance and permission register for every shipped asset.
- `SECURITY.md`: private vulnerability-reporting guidance.
- `.github/workflows/security-audit.yml`: enabled Gitleaks scans on pull requests, pushes to `main`, and the weekly schedule, including full Git-history scanning. The latest PR #140 run (48775028138) passed and reported no leaks.
- `.github/workflows/workflow-security.yml`: enabled, read-only zizmor audit of GitHub Actions workflows.
- `.github/workflows/godot-validation.yml`: Godot import, parse, interaction, mission and smoke-test checks.
- CodeQL is enabled for Python and JavaScript/TypeScript. It does not analyze GDScript.

## Owner actions in GitHub settings

The connected GitHub integration cannot currently administer branch-protection settings. The repository owner should review these settings in GitHub:

1. Open **Settings → Rules → Rulesets** (or **Settings → Branches**) and create an active ruleset for `main`.
2. Require a pull request before merging, with at least one approval if a second trusted reviewer is available.
3. Require the Godot validation, Web validation, CodeQL, Gitleaks and zizmor checks listed in `docs/SECURITY_HARDENING.md`.
4. Require conversation resolution and an up-to-date branch; block force pushes and branch deletion.
5. Keep administrator bypass disabled where practical, while preserving an owner recovery path.
6. Enable GitHub secret scanning and push protection if available for this account/repository.
7. Enable Dependabot alerts and security updates if available; weekly GitHub Actions version updates are configured separately.
8. Enable two-factor authentication or a passkey on the GitHub account; save recovery codes offline.
9. Review installed GitHub Apps and collaborators periodically. Grant only the minimum permissions needed.
10. Keep at least one dated backup outside the public repository, including original editable art, source documents, and evidence of authorship.

## Secrets and release hygiene

- Never put API keys, passwords, access tokens, signing keystores, private certificates, or database credentials in the repository or browser bundle.
- Store CI-only secrets in GitHub Actions Secrets; scope them to the narrowest environment and workflow that needs them.
- Do not expose secrets to workflows triggered by untrusted pull requests.
- Review Gitleaks findings manually. If a real secret was committed, revoke/rotate it immediately; deleting the line or rewriting Git history does not make an exposed credential safe.
- Keep Android signing keys and keystores outside Git, backed up securely, and never upload them as public workflow artifacts.
- Before each release, check asset provenance, third-party licences, attribution requirements, copyright notice, and build contents.
- Create versioned releases and preserve the source commit and build checksums. A checksum detects accidental changes only if the expected checksum is stored somewhere trustworthy.

## Game runtime integrity — realistic limits

A local manifest of file hashes can detect accidental corruption, but it is not strong anti-tamper protection if an attacker can change both the game and the manifest. Do not embed a secret master key in a client-side Android game. Strong verification requires a trusted signing key kept outside the repository and a verifiable signed release process. Even then, this raises the cost of tampering; it cannot prevent copying of public source.

## What is and is not enabled

| Control | Status verified on 2026-12-11 |
|---|---|
| Public repository retained | Enabled |
| Copyright notice and asset register | Present |
| Security reporting policy | Present |
| Gitleaks changed-commit and history scanning | Enabled; PR #140 run 48775028138 passed and reported no leaks |
| CodeQL | Enabled for Python and JavaScript/TypeScript; GDScript is not analyzed |
| GitHub Actions workflow security audit | Enabled; PR #140 zizmor run 48775028169 passed at configured high-severity/high-confidence thresholds |
| Godot and Web validation | Enabled; PR #140 Godot and Chromium validation checks passed |
| Dependabot Actions updates | Weekly update configuration present; alert and security-update settings are not verified |
| Branch protection / ruleset for `main` | **Not enabled**; GitHub reports `protected: false` and the repository rulesets list is empty |
| GitHub secret scanning / push protection | Not verified; owner action required |
| Account 2FA / passkey | Not verified; owner action required |
| Vercel production firewall and baseline headers | Configured and active; external response-header and browser acceptance remain unverified |
| Vercel deployed app source in GitHub | **Not present** at the deployed `src/` paths; source-to-deployment reproducibility remains a priority gap |
| Vercel Blob asset delivery | Runtime error summary recorded six `429 Too Many Requests` fetch errors; investigate before claiming reliable asset delivery |
| Private off-site source/artwork backup | Owner action required; not verified |
| Signed Android releases | Future release task; not configured |

The control-plane evidence, deployment identifiers, exact workflow runs and remaining verification boundaries are recorded in [SECURITY_HARDENING.md](SECURITY_HARDENING.md). A passing workflow does not certify the live website or the GitHub account.

## Official GitHub guidance

- Branch protection: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches
- Repository rulesets: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets
- Secret scanning: https://docs.github.com/en/code-security/secret-scanning/introduction/about-secret-scanning
- Push protection: https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection
- Dependabot alerts: https://docs.github.com/en/code-security/dependabot/dependabot-alerts/about-dependabot-alerts
- Two-factor authentication: https://docs.github.com/en/authentication/securing-your-account-with-two-factor-authentication-2fa

This document is an operational checklist, not a guarantee against copying or a substitute for legal advice.
