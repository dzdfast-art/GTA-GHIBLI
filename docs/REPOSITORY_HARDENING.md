# GTA GHIBLI — Public Repository Hardening

This plan keeps the repository **Public** so the connected development workflow can continue. It reduces accidental damage and secret exposure; it cannot stop people from viewing or forking public source code.

## Protections added in the repository

- `COPYRIGHT.md`: project rights notice and public-repository limitations.
- `docs/OWNERSHIP_AND_ASSET_REGISTER.md`: provenance and permission register for shipped assets.
- `SECURITY.md`: private vulnerability-reporting guidance.
- `.github/workflows/security-audit.yml`: scheduled and change-triggered Gitleaks scanning of changed commits and the complete Git history.
- `.github/workflows/codeql.yml`: CodeQL analysis for JavaScript/TypeScript, Python and GitHub Actions workflow code.
- `.github/dependabot.yml`: weekly update checks for GitHub Actions dependencies.
- `.github/workflows/godot-validation.yml`: import, parsing, privacy-audit, interaction, mission and runtime smoke tests.

## Verified automation evidence — 2026-12-10

Latest inspected `main` commit: `0515c1ec994cbfc1fc441eae0b92b97dd0aba836`.

| Control | Latest run | Verified result |
|---|---:|---|
| Gitleaks secret scan | [48609518691](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48609518691) | PASS. Full-history scan examined 2,312 commits / about 1.08 GB and reported **no leaks found**. |
| CodeQL | [48609518862](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48609518862) | PASS. Python and JavaScript/TypeScript analyses completed and uploaded SARIF results. |
| Godot validation | [48609518798](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48609518798) | PASS. All listed validation, privacy, import, regression and main-scene smoke-test steps succeeded. |

**Interpretation limits:** a successful CodeQL workflow means analysis ran and results uploaded; it does not by itself mean there are zero CodeQL alerts. The connected GitHub integration did not expose the alert inventory, so the alert count and triage state remain unverified. A clean Gitleaks run means no matching credential pattern was found in the scanned history; it does not prove that no secret exists in external services, account settings, deployment variables or unscanned systems.

## Repository settings that still need owner verification

The repository rulesets endpoint returned an empty list (`[]`) on 2026-12-10. The classic `main` branch-protection endpoint returned HTTP 403 to the connected integration, so classic branch protection could not be inspected. Do not treat the empty rulesets list as proof that classic branch protection is absent.

The following controls are **not verified as enabled**:

1. Classic branch protection for `main`: require pull requests, required status checks, conversation resolution, and block force pushes and branch deletion.
2. GitHub secret scanning and push protection.
3. Dependabot vulnerability alerts and security updates. The weekly GitHub Actions update configuration is present, but that is not proof that vulnerability alerts are enabled.
4. The GitHub account's two-factor authentication or passkey.
5. Review of collaborators, GitHub Apps, fine-grained tokens and their scopes.
6. Private off-site backups of original editable art, source documents and authorship evidence.

The connected integration could write to repository branches, but it could not administer the branch-protection endpoint. These owner-level settings cannot be enabled from this documentation change.

## Actions workflow risk controls

- The CodeQL and secret-scan workflows declare read-only repository permissions plus only the additional permission needed to upload code-scanning results.
- The Web validation workflow uses `contents: read` and checks out source with persisted credentials disabled.
- The Pages deployment workflow requests Pages and OIDC permissions because it publishes a site. Keep this workflow restricted to trusted `main` changes and the intended protected deployment environment.
- The forest-audio LFS workflow grants `contents: write` only to its single publishing job because it commits a generated LFS object to `main`. This is a high-impact permission: preserve its narrow path filters, keep it off pull-request events, and protect `main` with required review/checks before accepting workflow changes.
- Do not expose repository or environment secrets to workflows that execute untrusted pull-request code.
- Review every third-party action before use. Prefer immutable full commit-SHA references over mutable version tags, and update pinned SHAs only after verifying the upstream release.

## Secrets and release hygiene

- Never put API keys, passwords, access tokens, signing keystores, private certificates, database credentials or personal information in the repository.
- Store CI-only secrets in GitHub Actions Secrets; scope them to the narrowest environment and workflow that needs them.
- If a real secret is exposed, revoke or rotate it immediately. Deleting the line or rewriting Git history does not make an exposed credential safe.
- Keep Android signing keys and keystores outside Git, backed up securely, and never upload them as public workflow artifacts.
- Before each release, check asset provenance, third-party licences, attribution requirements, copyright notice and build contents.
- Create versioned releases and preserve the source commit and build checksums. A checksum detects accidental changes only if the expected checksum is stored somewhere trustworthy.

## Website and game security — realistic limits

- Public game source and static client assets can be viewed, downloaded and modified. No client-side anti-tamper code can make a public repository impossible to copy or guarantee that a modified client cannot be made.
- Do not put API secrets, private signing keys, database credentials or privileged tokens in browser JavaScript, Godot resources, WebAssembly, exported PCK files or public configuration. Anything shipped to a browser must be treated as public.
- The current connected Vercel project could not be inspected or deployed through the integration because project-level API calls returned HTTP 403. Therefore the Vercel domain's response headers, deployment settings, environment variables, access controls, WAF and live build have **not** been security-verified.
- GitHub Pages hosting is static. Repository workflows and clean source scans do not prove that a separately hosted website has secure response headers, safe third-party scripts, correct DNS, account MFA or effective DDoS/WAF protection.
- A local file-hash manifest can detect accidental corruption, but it is not strong anti-tamper protection if an attacker can change both the game and the manifest. Strong release verification requires a trusted signing key stored outside the repository and a verifiable signed release process. Even then, it raises the cost of tampering; it cannot prevent copying of public source.

## Current control status

| Control | Status |
|---|---|
| Public repository retained | Enabled by design |
| Copyright notice and asset register | Present |
| Security reporting policy | Present |
| Gitleaks workflow | Enabled; latest full-history scan passed with no leaks reported |
| CodeQL workflow | Enabled; latest analysis jobs passed; alert count not verified |
| Weekly Dependabot updates for GitHub Actions | Configured |
| Dependabot vulnerability alerts / security updates | Not verified |
| Repository rulesets | No repository rulesets returned by API on 2026-12-10 |
| Classic `main` branch protection | Not verified; endpoint inaccessible to connected integration |
| Secret scanning / push protection | Not verified |
| Account 2FA / passkey | Not verified |
| Collaborator / GitHub App / token review | Owner action required |
| Vercel deployment security | Not verified; project API returned 403 |
| Private off-site source/artwork backup | Owner action required |
| Signed Android releases | Future release task; not configured |

## Official GitHub guidance

- Branch protection: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches
- Secret scanning: https://docs.github.com/en/code-security/secret-scanning/introduction/about-secret-scanning
- Push protection: https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection
- Dependabot alerts: https://docs.github.com/en/code-security/dependabot/dependabot-alerts/about-dependabot-alerts
- Two-factor authentication: https://docs.github.com/en/authentication/securing-your-account-with-two-factor-authentication-2fa

This document is an operational checklist, not a guarantee against copying or a substitute for legal advice.
