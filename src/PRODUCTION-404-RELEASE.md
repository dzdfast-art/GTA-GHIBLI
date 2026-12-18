# Production 404 gate release checklist

This pull request is isolated. It does not change Vercel project settings, environment variables, the production alias, or the production deployment.

## Required Vercel configuration before a production release

1. Keep Preview deployment protection enabled.
2. After review and approval of this pull request, configure deployment protection so the Production custom domains can reach the application gate. Do not disable protection for Preview deployments.
3. Configure fresh Production-only values for `GTA_GHIBLI_ACCESS_PASSWORD` (at least 24 characters) and `GTA_GHIBLI_SESSION_SECRET` (at least 32 characters). Never reuse or disclose a credential that may have appeared in chat or logs.
4. Confirm the Vercel project Root Directory is `src` and that the Production build uses the approved commit.
5. Only then schedule a separately approved Production deployment.

## Acceptance criteria

- Anonymous `GET /` returns the Arabic 404 document with HTTP 404.
- Anonymous `GET /index.html` returns the Arabic 404 document with HTTP 404 from the server, not a client-side redirect.
- Authenticated `GET /` redirects to `/index.html`.
- Authenticated `GET /index.html` serves the game entry document.
- Anonymous game asset and API requests remain denied.
- Preview remains protected by the existing Vercel deployment protection.
- The Production domain is tested externally only after a separately approved release.

## Current limitation

Vercel Deployment Protection is a project/deployment setting and cannot be changed by repository code. While it intercepts requests before the app, the app cannot render its own 404 page. This PR prepares the application-side gate but does not claim to fix the live Production domain.

## Test status note
The pull-request CI must pass on the final head commit before review; a prior failed run is not accepted as validation for a later commit.
