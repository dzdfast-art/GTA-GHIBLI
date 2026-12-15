# Genspark branch recovery record

Date: 2026-12-15

## Independently verified

- The requested branch name was absent from GitHub before recovery.
- The claimed local Genspark commit 965e8dd430700da216d533a7d903d8faf01c765d was not present in GitHub.
- The repository default branch was main at 464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b.
- The connected GitHub integration has push permission.

## Recovery action

The requested branch name was recreated from the verified main commit. This restores the remote branch name, not the missing local Genspark Git object.

The exact historical commit SHA cannot be recreated from its SHA string. A Git commit hash is derived from its tree, parent(s), author, committer, timestamps, and message. The Genspark workspace archive URL supplied in the conversation was not accessible to this execution environment, so its exact 273-file tree cannot be recovered from that unavailable local checkout.

A new replacement commit is therefore created on the same branch. It must not be described as the original Genspark commit.

## Replacement scope

- Add an all-direction joystick and touch-camera regression test.
- Run four high-memory runtime tests independently on GitHub-hosted runners.
- Add a Godot 4.7.2 Android ARM64 export and APK metadata workflow.
- Add browser render instrumentation and desktop/mobile screenshots to the temporary Web preview workflow.
- Preserve main unchanged; no merge and no production deployment.

## Acceptance limits

A passing export workflow proves only the scoped build/test. It does not prove physical-device gameplay. Browser screenshot and WebGL draw-call evidence apply only to the export tested by that CI run; they do not prove every public hosting target or a Vercel-protected deployment is available.
