# Production 404 gate release checklist

This pull request is isolated. It does not change Vercel project settings, environment variables, the production alias, or the production deployment.

## Required Vercel configuration before a production release

1. Keep Vercel Authentication enabled for Preview deployments.
2. Set the Vercel Authentication scope to **Standard Protection** (`ssoProtection.deploymentType: prod_deployment_urls_and_all_previews`). This protects Preview deployments and generated deployment URLs while allowing the Production custom domain to reach the application gate. Do not use **All Deployments** (`all`), because it gates the Production domain before application code runs. Do not disable protection globally.
3. Configure fresh Production-only values for `GTA_GHIBLI_ACCESS_PASSWORD` (at least 24 characters) and `GTA_GHIBLI_SESSION_SECRET` (at least 32 characters). Current project inspection showed these variables are configured only for an older Preview branch, not for Production. Never reuse or disclose a credential that may have appeared in chat or logs.
4. Confirm the Vercel project Root Directory is `src` and that the Production build uses the reviewed, approved commit.
5. Before exposing the Production endpoints, configure edge-level rate limits keyed by client IP for both `POST /api/access` (to slow password guessing) and `POST /api/404-view` (to prevent unauthenticated telemetry flooding). Same-origin checks are not authentication or a durable rate limit. The current serverless handlers do not implement durable distributed throttling; do not treat process-local throttling as sufficient.
6. Only then schedule a separately approved Production deployment.

## Acceptance criteria

- Anonymous `GET /` returns the Arabic 404 document with HTTP 404, not a Vercel login page.
- Anonymous `GET /index.html` returns the Arabic 404 document with HTTP 404 from the server, not a client-side redirect.
- Authenticated `GET /` redirects to `/index.html`.
- Authenticated `GET /index.html` serves the game entry document.
- Anonymous game asset and API requests remain denied.
- Preview deployment protection remains enabled after the scope change.
- The Production custom domain is tested externally after release; verify response status, response body, redirects, cookies, and protected asset behavior.

## Current limitation

Vercel Deployment Protection is a project/deployment setting and cannot be changed by repository code. While it intercepts requests before the app, the app cannot render its own 404 page. The project currently has Vercel Authentication scope set to **All Deployments**, and required access/session secrets are absent from Production. This PR prepares the application-side gate but does not claim to fix the live Production domain.

## Test status note

The pull-request CI must pass on the final head commit before review; a prior failed run is not accepted as validation for a later commit. A successful Preview build is not proof of anonymous browser access while Vercel Authentication still intercepts Preview requests.
