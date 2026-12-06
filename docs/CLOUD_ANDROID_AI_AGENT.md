# Cloud Android AI Agent QA

## Current stage
A manually triggered GitHub Actions workflow runs a disposable Android x86_64 emulator on a hosted runner. A Gemini vision model inspects screenshots and chooses bounded UI actions. It does not connect to the owner's physical phone.

The agent can tap, swipe, wait, press Back, or stop. Evidence includes numbered screenshots, JSON report, logcat, APK SHA-256 and size. This is experimental and does not prove the game controls work.

## One-time setup
1. Create a Gemini API key at https://aistudio.google.com/app/apikey.
2. In GitHub, open Settings -> Secrets and variables -> Actions -> New repository secret.
3. Set the secret name to GEMINI_API_KEY and paste the key. Never put it in source files, workflow inputs, issues, or chat.
4. Open Actions -> Cloud Android AI Agent QA -> Run workflow.
5. Supply a direct HTTPS APK download URL that does not require interactive login. Default package is org.gtaghibli.game.qa.
6. Start the workflow, then download its artifact from the completed run.

## Cost and privacy
- GitHub Actions minutes and Gemini API usage are governed by current account quotas and terms. Do not assume unlimited free usage. Check current usage in Google AI Studio; do not enable billing if you require zero cost.
- Workflow permissions are read-only for repository contents and it runs only by manual dispatch.
- APK is downloaded to the ephemeral runner and installed only in a disposable emulator; it is not committed.
- The model has no arbitrary shell tool. The controller exposes only tap, swipe, wait, Back and stop.
- Do not add personal accounts or data to the emulator. Stop if login, payment or sensitive Android permissions appear.
- Evidence artifacts expire after 14 days.
- Cloud emulator results are not physical Infinix SMART 8 results.

## Limitations
- Requires a direct HTTPS APK URL; expiring Firebase/Actions blob links may fail. A stable public release asset is preferable.
- The initial agent is vision-guided, but can misread UI. Review screenshots and report; PASS is provisional.
- No true simultaneous multi-touch in this first version.
- API/model quota errors stop the run and are recorded.
- This workflow does not modify game code or repair defects automatically.
Trigger cloud Android AI agent test.
