# GTA-GHIBLI ULTIMATE ENGINE — Free GitHub Edition

This branch adds a no-paid-service engineering and Android QA assistant for GTA-GHIBLI.

## Current capabilities

- Offline Python diagnostics; no LLM API key or paid inference service.
- Regression tests for Android/Godot log classification. Explicit Android fatal exceptions, process death, GDScript errors, and shader compile/link failures fail the gate.
- Known non-fatal HWUI EGL_SUCCESS and optional Firebase default-options warnings are reported without failing the log classifier.
- Android privacy and OBJ surface-budget audits.
- Godot 4.7 resource import plus focused mobile-controls/camera and graphics regression tests.
- ARM64 and x86_64 debug APK export, APK archive/package identity checks, x86_64 API 35 emulator installation and launch, and uploaded logcat/screenshot/result evidence.
- A GitHub Actions summary showing the exact commit/ref and independent Godot and Android results.

## Workflow

The workflow is .github/workflows/gta-ghibli-ultimate-engine.yml.

- Push: the dedicated feature branch and agent/repair-* branches.
- Pull requests: relevant changes targeting main.
- Manual: workflow_dispatch.
- No paid API, repository secret, TinyFish, or external inference service is required.
- Token permissions are read-only. This workflow cannot push repair branches, open PRs, merge, publish releases, or change repository settings.

## Repair safety

This initial version is an evidence-first diagnostic and validation engine. It does not invent or apply arbitrary source edits. The next repair phase must use a narrow allowlist of deterministic fixes, each with:
1. A unique diagnostic signature and expected preimage.
2. Explicit allowed file paths.
3. A regression test that fails before and passes after the patch.
4. A branch named agent/repair-<issue>-<short-sha>.
5. A Draft PR only after the full Godot and Android gates pass.

No agent-created PR is merged automatically. A human must review and merge it.

## Limitations

- Scheduled workflows execute only after the workflow is merged into the repository default branch. Until then, use workflow_dispatch or push to this feature branch.
- GitHub Actions minutes, concurrency, and runner availability remain subject to current account policy. Public standard runners are generally free, but emulator execution consumes runner time.
- Emulator success does not prove physical Android device compatibility.
- General-purpose AI code generation is not included. This edition is deterministic and offline; a generative model would require a separately hosted local model or external inference service and is intentionally excluded from this free GitHub-only release.
