# GTA GHIBLI — Isolated Landing Page Fix

This folder contains an isolated copy of the landing page source updated on the branch
`fix/landing-site-mobile-nav-language-20261208`.

## Changes
- Replaced the inert language `span` with a keyboard-accessible language button.
- Added Arabic and English translations for the page's main navigation and content.
- Switching language updates the document `lang` and `dir` attributes (`ar/rtl` and `en/ltr`).
- Remembers the selected language in local storage, with a safe fallback when storage is unavailable.
- Restored horizontal scrolling for the mobile navigation without document-level horizontal overflow.
- Added visible keyboard-focus styling.

## Image assets
To avoid duplicating the 12 existing WebP assets, the page references the current public asset host:
`https://gta-ghibli-world.vercel.app/assets/`.
Keep those asset paths available when deploying this page.

## Browser checks
The exact committed HTML was loaded in an isolated browser context and measured at:
- `360×806`: document width 345px; navigation `scrollWidth=404px`, `clientWidth=325px`; horizontal navigation scrolling is available; Hero CTA remains within Hero; 12/12 images loaded.
- `720×1612`: document width 705px; navigation fits without horizontal scrolling; Hero CTA remains within Hero; 12/12 images loaded.
- `1440×900`: document width 1425px; navigation fits without horizontal scrolling; Hero CTA remains within Hero; 12/12 images loaded.

The language button was clicked in both directions:
- Arabic to English: `lang=en`, `dir=ltr`, first navigation item becomes `Home`.
- English to Arabic: `lang=ar`, `dir=rtl`, first navigation item becomes `الرئيسية`.

## Verification limits
- The Vercel Preview deployment is protected by the project's Preview SSO setting; direct browser access redirects to Vercel login. The HTML above was browser-tested in an isolated context, and the Vercel deployment endpoint independently returned HTTP 200.
- The PDF design reference was not available in the accessible files, so exact reference matching has not been claimed.
- No physical Infinix SMART 8 device test was performed.
- Production aliases and the default Git branch were not modified.
