# Cloud Android AI Agent QA

## Purpose
Run the GTA GHIBLI Android ARM64 debug APK on a disposable Android x86_64 emulator hosted by GitHub Actions. Gemini inspects screenshots and selects bounded UI actions. This does not connect to, control, or test the owner's physical phone.

## Current test target
- APK: `GTA-GHIBLI-debug.apk`
- Package: `org.gtaghibli.game`
- Source: public GitHub Release asset `build-839f78878cb2`
- SHA-256: `87b29d90e464da970ac390e487374a2dc107a7ac59b0424ccbadf9810d201b6c`
- Size: `250768178` bytes

The workflow downloads this APK directly. No APK upload from the user's phone is required.

## One-time setup
1. Create a Gemini API key at https://aistudio.google.com/app/apikey.
2. In GitHub, open Settings -> Secrets and variables -> Actions -> New repository secret.
3. Set the secret name to `GEMINI_API_KEY` and paste the key. Never put the key in source files, workflow inputs, issues, or chat.
4. Push a commit to `feat/cloud-ai-android-agent` to start the workflow. The workflow intentionally does not require adding it to `main`.
5. Open Actions -> Cloud Android AI Agent QA and inspect the run and its evidence artifact.

## Touch coordinate handling
The model returns x/y coordinates normalized from 0 to 1000. The controller reads the exact PNG screenshot width and height, converts tap and both swipe endpoints to pixel coordinates, clamps them to the screenshot bounds, and records the applied pixel coordinates in each step. It does not pass normalized values directly to Android input.

The Android system prompt labelled "Viewing full screen" may be dismissed only by tapping its visible "Got it" button. The agent is instructed to make at most two carefully targeted attempts, then stop rather than repeatedly tapping blindly.

## Gemini quota handling
- Requests are spaced by at least 6.2 seconds by default to remain below common per-minute free-tier request limits.
- Temporary HTTP 429/5xx/network responses receive bounded retries. A persistent quota or service block is recorded as `BLOCKED` and is not reported as a successful gameplay test.
- Free-tier quotas vary by project, model, and account. No unlimited free use is promised. Do not enable billing if zero cost is required.

## Completion and evidence
- Unit tests validate PNG dimensions, normalized-to-pixel mapping for tap and swipe, and strict overall pass criteria before the emulator starts.
- The workflow returns success only when every required test category (`intro`, `up`, `down`, `left`, `right`, `camera`, `stability`) is explicitly `PASS`.
- Any `FAIL` or `NOT_VERIFIABLE` result returns a non-zero workflow exit code. The artifact is still uploaded so failures remain inspectable.
- Evidence includes numbered screenshots, `agent-report.json`, logcat, APK SHA-256 and size. Artifacts are retained for 14 days.
- A green workflow must be corroborated by the JSON report and screenshots; the job status alone is insufficient.

## Safety and limitations
- Runs only on a temporary hosted Android emulator, not on the user's phone.
- The model has no arbitrary shell tool. The controller exposes only tap, swipe, wait, Back and stop.
- The workflow does not change game code or repair game defects.
- Do not add personal accounts or data to the emulator. Stop if login, payment, or sensitive Android permissions appear.
- The initial agent uses sequential swipes, not simultaneous multi-touch.
- Cloud emulator results are not proof of performance or input behavior on a physical Infinix SMART 8.
