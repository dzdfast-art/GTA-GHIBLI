# GTA GHIBLI — Private Backup and Incident Response Runbook

**Status:** Procedures documented; no private off-site backup or restore drill is claimed as completed.  
**Scope:** repository source, Git LFS objects, original artwork/assets, editable authoring material, release metadata, Vercel configuration evidence, and security incidents.

## 1. Backup policy

A GitHub repository copy is not an independent private backup. Keep at least one encrypted copy outside GitHub and Vercel, in a storage account or device controlled by the project owner.

Back up these categories:

- Full Git history and refs, plus every Git LFS object (a Git bundle alone contains LFS pointers, not the underlying binary objects).
- Original artwork, editable source documents, original 3D/audio assets, and authorship/provenance evidence.
- Non-secret project configuration: Godot project files, export presets with secret values removed, workflow files, deployment configuration, and a record of production domain/deployment identifiers.
- Release manifests, artifact SHA-256 values, version notes, and signed release checksums. Keep private signing keys in a separate encrypted key store; never put the keystore or passwords in Git or a general project archive.

Do not include decrypted Vercel/GitHub secrets, access tokens, signing passwords, recovery codes, or user data in a general backup archive. Back up credentials only through the owner’s approved secret-manager process.

## 2. Owner-operated backup procedure

Run this from a trusted workstation with the repository checked out and Git LFS installed. The destination must already be an encrypted, access-controlled volume or private remote mounted by the owner, and must be outside the repository working tree.

1. Confirm the owner can write to the destination and that it is not a public or shared folder.
2. Fetch all refs and LFS content:
   git fetch --all --prune
   git lfs fetch --all
3. Create a Git bundle containing all local refs:
   git bundle create GTA-GHIBLI-all-refs.bundle --all
4. Copy the LFS object store and required original source/assets into a separate archive. Include editable artwork and authorship evidence that is not tracked in Git.
5. Generate SHA-256 manifests for the bundle and every archive before encryption.
6. Encrypt the backup locally with an owner-controlled key before uploading or moving it off-device. Do not enter the key in shell history, source files, or chat.
7. Upload only the encrypted archive and its non-sensitive checksum manifest to the private destination.
8. Record backup date, source commit, archive hashes, destination, and responsible owner in a private backup log (not in the public repository).

## 3. Restore drill

A backup is not verified until restored.

1. Restore to an isolated temporary directory, never over the live working tree.
2. Verify the archive checksums before extraction.
3. Verify the Git bundle:
   git bundle verify GTA-GHIBLI-all-refs.bundle
4. Clone from the bundle into a new directory and restore the matching LFS objects. Run:
   git fsck --full
   git lfs fsck
5. Compare restored asset checksums with the backup manifest.
6. Open the Godot project and run the normal import/validation workflow. Export and smoke-test Web locally without publishing a public artifact.
7. Confirm original art/editable documents and authorship records are present and readable.
8. Record pass/fail, restore duration, missing files and corrective action in the private backup log.

## 4. Incident response

### Suspected GitHub credential or repository compromise
1. Preserve the event time, affected commit/run/actor IDs, relevant Actions logs and security alerts. Do not copy secrets into the incident record.
2. From GitHub account settings, revoke unknown sessions, OAuth/GitHub App access, fine-grained tokens and deploy keys. Rotate any potentially exposed token or password.
3. Review collaborator/admin permissions and workflow modifications. Temporarily disable suspicious workflows or restrict deployment permissions from the owner account.
4. Protect main with a ruleset requiring PRs, the required checks, review, conversation resolution and force-push/deletion restrictions.
5. Inspect the full Git history and artifacts for credential exposure. If a real secret was committed, revoke/rotate it even after removing the text from Git.

### Suspected Vercel or Blob compromise
1. Preserve deployment IDs, request IDs, timestamps, runtime logs and firewall events.
2. Use Vercel account settings to revoke unknown account sessions/access tokens and review team members/integrations.
3. Rotate compromised Blob credentials from the Vercel dashboard. Never reveal the old or new value in tickets or logs.
4. Review the Blob store, project environment-variable targets, deployment source/commit, preview protection, aliases and firewall/routing versions.
5. Deploy only from a fully recovered and reviewed source commit. Test a Preview deployment before any Production promotion.
6. Monitor runtime errors, Blob 429/5xx responses, unusual request rates and new deployments.

### Recovery and closure
1. Restore the last known-good source and assets from the verified encrypted backup.
2. Rebuild from a specific reviewed commit; verify build provenance and artifact SHA-256.
3. Run Gitleaks, CodeQL-supported languages, GDScript static checks, Godot validation, Web export/browser tests and relevant API tests.
4. Review normal browser behavior before restoring public traffic.
5. Record the incident timeline, root cause, credentials rotated, commits/deployments involved, restore evidence, and prevention actions.

## 5. Current project-specific gaps

- A private off-site backup destination has not been connected or supplied in this task.
- No encrypted backup was created.
- No restore drill was performed.
- No release signing key/keystore was read, backed up, or changed.
- Vercel runtime aggregation showed repeated Blob 429 errors for /api/game-asset; this is a resource/availability issue to investigate after the complete API source is recovered.
- Runtime log retention on the Hobby plan is limited; export important evidence to a private destination promptly. This runbook does not itself configure a log drain or retention policy.

**Completion rule:** mark backup/restore as complete only after an encrypted copy exists at a verified private destination and a restore drill passes. Mark incident response as tested only after a tabletop or controlled restore exercise has been recorded.
