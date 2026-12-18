# Production 404 gate release checklist

This pull request is isolated. It does not change `main`, assign the Production alias, or deploy the proposed application code to Production.

## Required Vercel configuration before a production release

1. Keep Vercel Authentication enabled for Preview deployments.
2. After the application gate has been deployed and verified, set the Vercel Authentication scope to **Standard Protection** (`ssoProtection.deploymentType: prod_deployment_urls_and_all_previews`). This protects Preview deployments and generated deployment URLs while leaving the Production domain public. Do not use **All Deployments** (`all`), because it intercepts Production before application code runs. Do not disable protection globally.
3. Configure fresh Production-only values for `GTA_GHIBLI_ACCESS_PASSWORD` (at least 24 characters) and `GTA_GHIBLI_SESSION_SECRET` (at least 32 characters). Current Vercel inspection shows these variables only on Preview for this branch, not on Production. Set them in Vercel's dashboard; never reuse or disclose any value from chat or logs.
4. Confirm the Vercel project Root Directory is `src` and that the Production deployment is built from the reviewed, approved commit.
5. Edge rate limiting is configured as one Hobby-compatible WAF rule because Hobby allows one rate-limiting rule per project. It matches either `POST /api/access` or `POST /api/404-view`, counts by source IP using a fixed 60-second window, allows 10 matching requests per IP per window, and denies excess requests with HTTP 403. The two endpoint branches share that per-IP budget. This protects password attempts and public telemetry; it does not rate-limit normal page GETs or game asset GETs. If separate limits are later required, use a supported additional rate-limit capacity or an external distributed limiter. Same-origin checks are not authentication or a durable rate limit.
6. Bot Protection remains active in **Log** mode. The latest anonymous probe received no HTTP 429 across its five requests, but this is a sample, not a guarantee that 429 can never recur. Log mode also does not challenge detected bots.
7. Only after the Production-only secrets and reviewed code are in place should a separately approved Production release be scheduled.

## Acceptance criteria

- Anonymous `GET /` returns the Arabic 404 document with HTTP 404, not a Vercel login page.
- Anonymous `GET /index.html` returns the Arabic 404 document with HTTP 404 from the server, not a client-side redirect.
- Authenticated `GET /` redirects to `/index.html`.
- Authenticated `GET /index.html` serves the game entry document.
- Anonymous game asset and API requests remain denied.
- Preview deployment protection remains enabled after the SSO scope change.
- The Production domain is tested externally after release; verify response status, response body, redirects, cookies, and protected asset behavior.

## Current limitations

Vercel Deployment Protection is a project/deployment setting and cannot be changed by repository code. While it intercepts requests before the app, the app cannot render its own 404 page. The project currently has Vercel Authentication scope set to **All Deployments**, and the required access/session secrets are absent from Production. The proposed application gate is not yet deployed to Production.

The latest anonymous edge probe observed HTTP 302 redirects to Vercel Authentication on Production and Preview. It observed no HTTP 429 in the five tested requests, so it did not reach the application and cannot prove the Arabic 404. Production currently points to a stale deployment that predates `src/404.html`.

## Test status note

The pull-request CI must pass on the final head commit before review; a prior successful run is not acceptance for a later commit. A successful Preview build is not proof of anonymous Production access while Vercel Authentication intercepts requests.
