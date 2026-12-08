# GTA GHIBLI — Landing Page Reference Alignment

Branch: `fix/landing-site-mobile-nav-language-20261208`

## Visual source
The desktop layout was aligned against page 3 of the user-provided `GTA_GHIBLI_Visual_References.pdf`.

The reference composition includes:
- Brand at the left of the desktop header, a horizontal navigation row, and the language control at the right.
- A wide hero with the title and copy aligned to the left.
- Three upper cards: World, Characters, Gameplay.
- Three lower cards: Updates, five World Regions, Upcoming Features.
- A compact black-and-gold footer strip with social icons, a centered invitation, and a small highlighted tag.

## Implemented changes
- Functional Arabic/English toggle for the main navigation and page copy.
- Correct document language and direction: `ar/rtl` and `en/ltr`.
- Persists the language choice in local storage with a safe fallback.
- Horizontally scrollable mobile navigation at narrow widths.
- Desktop header and content-card order adjusted to match the reference composition.
- World card image placed to the right of its text; Gameplay image placed to the left of its text.
- Character portraits and region thumbnails ordered left-to-right.
- Motorcycle gameplay image replaces the incorrect main-menu thumbnail.
- Added matching Updates and Upcoming Features image crops.
- Removed the tall extra gallery/notice block; the Gallery navigation link targets the region gallery.
- Added the compact gold-and-black footer composition.

## Added visual crops
- `landing-site/assets/gameplay-reference.webp`
- `landing-site/assets/updates-reference.webp`
- `landing-site/assets/features-reference.webp`

The HTML loads these crops from this public branch using `raw.githubusercontent.com`. Existing original site images remain served from the existing public asset host.

## Browser verification
The exact latest committed HTML was loaded in a browser context and tested at four viewport sizes:

| Viewport | Document width | Navigation | Hero CTA | Image elements |
|---|---:|---|---|---:|
| 360×806 | 345px | Horizontal scroll: 392px / 319px | Inside Hero | 13/13 |
| 720×1612 | 705px | Fits; no scroll required | Inside Hero | 13/13 |
| 1280×900 | 1280px | Fits; no scroll required | Inside Hero | 13/13 |
| 1440×900 | 1425px | Fits; no scroll required | Inside Hero | 13/13 |

At every viewport, the document width did not exceed the viewport width. The language button was clicked in both directions:
- Arabic → English: `lang=en`, `dir=ltr`, first navigation item becomes `Home`.
- English → Arabic: `lang=ar`, `dir=rtl`, first navigation item becomes `الرئيسية`.

## Verification limits
- Browser testing used the exact committed HTML in an isolated browser context. It was not a physical Infinix SMART 8 device test.
- The Vercel Preview deployment is SSO-protected, so a normal browser may ask for Vercel sign-in even though Vercel's deployment fetch confirms the page returns HTTP 200.
- No production domain alias, default Git branch, or merged pull request was changed.
