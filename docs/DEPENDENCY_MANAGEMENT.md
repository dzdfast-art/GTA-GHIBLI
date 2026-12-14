# Dependency and production-source integrity

## Sources of truth

- `src/package.json` tracks the production Vercel API application's direct npm dependency, `@vercel/blob@2.9.0`. It pins the transitive `@vercel/oidc` override to `4.0.9`, which was selected by the preceding dependency audit.
- `src/package-lock.json` is committed. It was recovered from the GitHub Actions dependency-audit artifact for PR #148, not regenerated from a guessed dependency graph. It is lockfile version 3, contains 32 package records, and its SHA-256 is `eaf14e03ff86724b2d88d3588d7b4b3eb4d32ca8f8faaa86303d10548c054c08`.
- `src/vercel.json` was recovered from the original Vercel deployment file contents. It preserves the 60-second configuration for `api/game-asset.js` and the eight asset rewrites.
- `tools/browser/package.json` and `tools/browser/package-lock.json` track Playwright browser-test dependencies.
- `tools/audio/requirements.txt` tracks NumPy for the audio-generation tool.
- `tools/security/requirements.txt` tracks the GDScript parser and Python vulnerability scanner.
- `.github/dependabot.yml` covers GitHub Actions, npm at `/src` and `/tools/browser`, and pip at `/tools/audio` and `/tools/security`, all weekly with a seven-day version-update cooldown. Dependabot security updates are not delayed by that version-update cooldown.

## Required installation, testing, and audit behavior

The `Dependency and production-source integrity audit` workflow validates all tracked supported dependency manifests against the Dependabot ecosystem/directory entries. It also tests that every explicit pip requirements path referenced by a workflow resolves to a tracked file.

For Node, the workflow uses Node `26.x`, matching the Vercel project major version observed during this audit. It runs `npm ci` against the committed Vercel app lockfile and the existing browser-tool lockfile. The app API route has a Node built-in test suite that exercises its allowlist, GET/HEAD signing scope, short expiries, redirect host/path validation, method handling, CORS preflight, and fail-closed error paths. The workflow then runs `npm audit --audit-level=low` for each dependency tree and checks that `npm ci` did not rewrite either lockfile. Python requirements are installed from their tracked files and audited independently with `pip-audit`.

A clean installation and a zero-finding audit are evidence for the exact commit and toolchain tested. Mocked API unit tests prove the handler's request/response contract; they do not prove that the production Blob store accepts the signed URL or that the browser completes a range download.

## Private game-asset API replacement

The complete original `src/api/game-asset.js` source could not be recovered byte-for-byte: it is not present in the inspected Git commit tree, and Vercel's deployment-file response truncated the returned content. This PR therefore adds a **new replacement**, not a claim that the original handler has been reconstructed.

The replacement uses `issueSignedToken` and `presignUrl` from `@vercel/blob` to create a short-lived URL for one specific private Blob pathname and one operation. It supports only the eight asset names already present in the production rewrite allowlist. Earlier successful build-session upload commands used the verified object path prefix `gta-ghibli/` for those same eight filenames. GET requests receive a GET-only URL; HEAD requests receive a HEAD-only URL. The delegation expires after ten minutes and the URL after five minutes. The handler redirects the browser directly to the Blob object instead of proxy-streaming the full binary through the Vercel Function; it validates HTTPS, the private Vercel Blob host, the exact expected pathname, and both signed query parameters before returning the redirect. Unknown assets and methods are rejected, and provider details or signed material are not written to logs.

The eleven local unit tests include mocked signing-function tests for the route and a byte-level SHA-1 check for the recovered homepage, plus a consistency check that the Vercel rewrites match the route allowlist. They verify source invariants and the code contract, not a live Blob transaction. Production Blob acceptance, byte-range responses, browser/WebGL loading, and whether this change removes the previously observed Blob HTTP 429 errors remain open until a Preview deployment can be tested with the correct Vercel project root and environment. The new handler is not byte-for-byte identical to the historical deployed handler, so no API source checksum match is claimed.

## Production source integrity — still incomplete

The inspected production Vercel deployment contains these files:

- `src/index.html`
- `src/api/game-asset.js`
- `src/package.json`
- `src/vercel.json`
- the generated `out/api/game-asset` function

The exact production HTML is present in this PR and the separate PR #156 branch. The file is 5,444 bytes and its SHA-1 is `d5edcb52ed7011f2f12cf09cf8d0f2584e6e7eca`, matching the Vercel deployment file identifier; a unit test verifies that digest. This PR also tracks the exact package manifest, lockfile and Vercel routing configuration. The API handler source in Git is a documented replacement implementation, not the original deployment source. Its byte-level provenance therefore remains unverified.

The production deployment's recorded Git commit tree did not contain the `src/` application source. The project reports a repository-root entrypoint of `.`; the latest PR #157 preview also used `.` and completed in approximately 104 ms without showing a clean installation of the `src/` application. The earlier production build log shows root-level dependency installation, but not `npm ci` from `src/package-lock.json`. The correct Vercel root directory/build behavior must be verified on a Preview deployment before changing the persistent project setting or promoting production.

## Deployment evidence and release gate

At the time of this remediation, the last recorded production deployment references commit `20406acaf606532902e1cf0db0d942aa93fd4372`, while the inspected `main` head is `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`. A deployment marked `READY` only proves that Vercel completed that deployment; it does not prove it used the current main commit, the committed lockfile, or a successful browser/runtime test.

The runtime error query returned 26 historical occurrences of Blob HTTP 429 on `/api/game-asset`, across three users, with the last event at `2026-12-13T23:34:02Z`. A separate query covering the latest 50 minutes at the time of this check returned no error logs. The historical group does not prove that the error is still occurring now, and the quiet short window does not prove the underlying issue is resolved.

Live browser checks previously encountered Vercel's Security Checkpoint HTTP 429 from the automated test environment. This is an access limitation, not proof that the site is down or proof that the application works. Production acceptance remains unverified.

Do not claim the source-to-deployment chain is complete until all of the following are demonstrated on the same approved commit: complete Git source for the HTML and API handler; successful clean npm install and audit from the committed lock; Vercel build logs showing the intended root directory and Node major; production deployment metadata matching the approved commit; production alias pointing to that deployment; and successful browser/API/game-asset acceptance including GET, HEAD, and byte-range behavior.

## Review and safety

Dependabot updates are proposals, not automatic approvals. Review their changes and run relevant application tests before merging. This remediation is staged on a dedicated branch; it does not directly modify `main`, alter Vercel project settings, rotate environment variables, change aliases, or deploy to production.
