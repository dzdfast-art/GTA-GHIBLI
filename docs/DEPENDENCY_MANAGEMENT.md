# Dependency and production-source integrity

## Sources of truth

- `src/package.json` tracks the production Vercel API application's direct npm dependency, `@vercel/blob@2.9.0`. It pins the transitive `@vercel/oidc` override to `4.0.9`, which was selected by the preceding dependency audit.
- `src/package-lock.json` is now committed. It was recovered from the GitHub Actions dependency-audit artifact for PR #148, not regenerated from a guessed dependency graph. It is lockfile version 3, contains 32 package records, and its SHA-256 is `eaf14e03ff86724b2d88d3588d7b4b3eb4d32ca8f8faaa86303d10548c054c08`.
- `src/vercel.json` was recovered from the original Vercel deployment file contents. It preserves the 60-second configuration for `api/game-asset.js` and the eight asset rewrites.
- `tools/browser/package.json` and `tools/browser/package-lock.json` track Playwright browser-test dependencies.
- `tools/audio/requirements.txt` tracks NumPy for the audio-generation tool.
- `tools/security/requirements.txt` tracks the GDScript parser and Python vulnerability scanner.
- `.github/dependabot.yml` covers GitHub Actions, npm at `/src` and `/tools/browser`, and pip at `/tools/audio` and `/tools/security`, all weekly with a seven-day version-update cooldown. Dependabot security updates are not delayed by that version-update cooldown.

## Required installation and audit behavior

The `Dependency and production-source integrity audit` workflow validates all tracked supported dependency manifests against the Dependabot ecosystem/directory entries. It also tests that every explicit pip requirements path referenced by a workflow resolves to a tracked file.

For Node, the workflow uses Node `26.x`, matching the Vercel project major version observed during this audit. It runs `npm ci` against the committed Vercel app lockfile and the existing browser-tool lockfile, then runs `npm audit --audit-level=low` for each tree and checks that `npm ci` did not rewrite either lockfile. Python requirements are installed from their tracked files and audited independently with `pip-audit`.

A clean installation and a zero-finding audit are evidence for the exact commit and toolchain tested. They do not prove that an untracked deployed handler is correct or that a production deployment used these files.

## Production source integrity — still incomplete

The inspected production Vercel deployment contains these files:

- `src/index.html`
- `src/api/game-asset.js`
- `src/package.json`
- `src/vercel.json`
- the generated `out/api/game-asset` function

The exact production HTML is restored on the separate PR #156 branch. This PR restores the exact package manifest, lockfile and Vercel routing configuration. The deployed API handler source is not present in the inspected Git history or in PR #145/PR #148. Vercel's file-content API truncates that source response, and a browser retrieval was blocked by Vercel Security Checkpoint HTTP 429. The handler has therefore not been recreated or guessed. Its full source, checksum, range handling, conditional requests, blob authorization and error behavior remain to be recovered and validated.

The Vercel project currently reports a GitHub link to `dzdfast-art/GTA-GHIBLI`, but the preview created from PR #156 built from repository root `.` and completed in 94 ms without installing the `src/` application. This is not proof of a successful Vercel application build. The correct Vercel root directory/build command and complete API source must be verified before changing project settings or promoting a production deployment.

## Deployment evidence and release gate

At the time of this remediation, the last recorded production deployment references commit `20406acaf606532902e1cf0db0d942aa93fd4372`, while the inspected `main` head is `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`. A deployment marked `READY` only proves that Vercel completed that deployment; it does not prove it used the current main commit, the committed lockfile, or a successful browser/runtime test.

Live browser checks currently encounter Vercel's Security Checkpoint HTTP 429 from the automated test environment. This is an access limitation, not proof that the site is down or proof that the application works. Production acceptance remains unverified.

Do not claim the source-to-deployment chain is complete until all of the following are demonstrated on the same approved commit: complete Git source for the HTML and API handler; successful clean npm install and audit from the committed lock; Vercel build logs showing the intended root directory and Node major; production deployment metadata matching the approved commit; production alias pointing to that deployment; and successful browser/API/game-asset acceptance.

## Review and safety

Dependabot updates are proposals, not automatic approvals. Review their changes and run relevant application tests before merging. This remediation is staged on a dedicated branch; it does not directly modify `main`, alter Vercel project settings, rotate environment variables, change aliases, or deploy to production.
