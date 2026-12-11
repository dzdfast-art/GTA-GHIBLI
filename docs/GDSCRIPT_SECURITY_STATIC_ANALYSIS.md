# GTA GHIBLI — GDScript Security Static Analysis

This check supplements, and does not replace, Godot's parser and human review.

## Automated checks

- All tracked GDScript files are passed through the Godot 4.7 parser in CI.
- `tools/security/check_gdscript_security.py` rejects direct process execution through `OS.execute` / `OS.create_process` and dynamic JavaScript evaluation through `JavaScriptBridge.eval`.
- The only production `HTTPRequest` clients are the two approved Arabic voice clients. The guard requires the central URL validator, redirect blocking, and a finite response-size limit in both.
- The scanner reports dynamic resource loading and file-write call sites for review; these are not automatically prohibited because Godot uses them for local game resources and saves.

## Boundaries

This is repository-specific static policy, not a claim that CodeQL supports GDScript or that every semantic vulnerability can be proven absent. New HTTP clients or new process/evaluation APIs require an explicit reviewed change to the policy and tests. File operations must continue to use project resources or user-scoped save/cache paths; online authority must never be inferred from local saves.
