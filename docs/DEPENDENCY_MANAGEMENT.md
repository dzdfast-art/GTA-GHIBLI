# Dependency management and vulnerability review

## Sources of truth

- `src/package.json` tracks the production Vercel API application's declared npm dependency, mirrored from the current Vercel deployment manifest. It overrides `@vercel/oidc` to patched `4.0.9` because the first audit found an affected transitive Zod chain in the resolved Vercel dependency tree.
- `src/vercel.json` was recovered byte-for-byte from the current production deployment's file listing/content and tracks the game-asset function duration and static-asset rewrite allowlist.
- `tools/browser/package.json` tracks Playwright `1.66.0` used by browser acceptance workflows; this is newer than the affected `<1.55.1` range detected in the first audit.
- `tools/audio/requirements.txt` tracks the Python dependency used by the audio-generation tool.
- `tools/security/requirements.txt` tracks the GDScript parser and Python vulnerability scanner.
- `.github/dependabot.yml` checks GitHub Actions, both npm directories, and the Python standard `requirements.txt` manifests in `/tools/audio` and `/tools/security` weekly. `tools/security/validate_dependabot_coverage.py` checks every tracked supported npm/Python manifest on each PR so future dependency directories cannot silently be omitted.

## Vulnerability checks

The `Dependency vulnerability audit` workflow resolves npm lock data in the ephemeral runner and runs `npm audit --audit-level=low` for both npm manifests, so low, moderate, and high findings fail the job. It installs the tracked Python requirements and runs `pip-audit` against each requirements file. A separate validator enumerates tracked npm/Python dependency manifests and fails if a manifest has no matching weekly Dependabot ecosystem/directory entry, if an entry is unused, or if the schedule is not weekly. It runs for pull requests, dependency-manifest/config pushes, weekly, and manually.

Generated npm lock data in CI is temporary; it is not committed by the workflow. Direct dependency declarations are pinned in Git, while transitive dependency resolution is refreshed during each audit. For reproducible production installs, commit the deployment's actual npm lockfile and use `npm ci` whenever the Vercel application is managed from this repository. The current PR does not fabricate a lockfile for a deployment source that is not present in the Git tree.

## Vercel source-of-truth limitation

The production deployment inspected during this remediation identifies Git commit `20406acaf606532902e1cf0db0d942aa93fd4372`, but that commit's Git tree does not contain a `src/` directory. The deployment file listing does contain `src/api/game-asset.js`, `src/index.html`, `src/package.json`, and `src/vercel.json`. The exact `package.json` and `vercel.json` were recovered and tracked on this PR branch. The Vercel file-content response truncated the larger `src/api/game-asset.js` and `src/index.html` files; they were not guessed or reconstructed. Therefore the production deployment is not yet fully reproducible from the repository. Recover the complete API handler and HTML entrypoint from the original build/source owner, compare their checksums and security behavior, then add them with tests before claiming the source-to-deployment provenance gap is closed.

## Review policy

Dependabot pull requests are proposals, not automatic approvals. Review release notes and compatibility, run the relevant application/CI tests, inspect npm and Python audit results, and merge only after all required checks pass. No dependency update is automatically merged by this workflow.
