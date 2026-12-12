# Dependency management and vulnerability review

## Sources of truth

- `src/package.json` tracks the production Vercel API application's declared npm dependency, mirrored from the current Vercel deployment manifest. It overrides `@vercel/oidc` to patched `4.0.9` because the first audit found an affected transitive Zod chain in the resolved Vercel dependency tree.
- `tools/browser/package.json` tracks Playwright `1.66.0` used by browser acceptance workflows; this is newer than the affected `<1.55.1` range detected in the first audit.
- `tools/audio/requirements.txt` tracks the Python dependency used by the audio-generation tool.
- `tools/security/requirements.txt` tracks the GDScript parser and Python vulnerability scanner.
- `.github/dependabot.yml` checks GitHub Actions, both npm directories, and the Python standard `requirements.txt` manifests in `/tools/audio` and `/tools/security` weekly.

## Vulnerability checks

The `Dependency vulnerability audit` workflow resolves npm lock data in the ephemeral runner and runs `npm audit --audit-level=high` for both npm manifests. It installs the tracked Python requirements and runs `pip-audit` against each requirements file. It runs for pull requests, relevant pushes, weekly, and manually.

Generated npm lock data in CI is temporary; it is not committed by the workflow. Dependency declarations and exact currently selected versions remain tracked in Git. A committed lockfile should be added if the Vercel app adopts a lockfile-based deployment/install policy.

## Vercel source-of-truth limitation

The production deployment inspected during this remediation contains `src/package.json` with `@vercel/blob` pinned to `2.9.0`. The manifest is now tracked in this repository so Dependabot can monitor it. The deployed `src/api/game-asset.js` and related Vercel source files were not present at the corresponding paths in the inspected GitHub `main` tree. This change does not claim to restore that missing source-to-deployment link; that remains a separate repository/deployment provenance issue and must be resolved before claiming the Vercel application is fully reproducible from Git.

## Review policy

Dependabot pull requests are proposals, not automatic approvals. Review release notes and compatibility, run the relevant application/CI tests, inspect npm and Python audit results, and merge only after all required checks pass. No dependency update is automatically merged by this workflow.
