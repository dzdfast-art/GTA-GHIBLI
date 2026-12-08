# GTA GHIBLI - Landing page reference alignment

Branch: `fix/landing-site-mobile-nav-language-20261208`

## Source reference
The layout was aligned against page 3 of `GTA_GHIBLI_Visual_References.pdf`: left-side brand, horizontal navigation with language control at the right, panoramic hero, three-column upper cards, three-column lower cards, and a black/gold footer strip.

## Changes
- Kept the working Arabic/English language toggle with `ar/rtl` and `en/ltr`.
- Restored horizontally scrollable mobile navigation.
- Reordered the desktop header and content cards to match page 3.
- Reordered character portraits and region thumbnails in their intended visual sequence.
- Changed the gameplay thumbnail from the main-menu screenshot to the motorcycle gameplay crop from page 3.
- Added matching update and upcoming-feature thumbnails cropped from page 3.
- Replaced the tall gallery/notice block with a compact region-gallery anchor so the page matches the reference's one-screen structure more closely.
- Added a compact dark/gold footer composition.

## Added visual assets
- `landing-site/assets/gameplay-reference.webp`
- `landing-site/assets/updates-reference.webp`
- `landing-site/assets/features-reference.webp`

The HTML loads these files from this public GitHub branch via raw.githubusercontent.com. Existing site images remain on the current production asset host.

## Verification scope
The previous language/mobile-nav test results apply to the earlier commit only. This reference-layout commit still needs a fresh browser pass at desktop and mobile sizes before the new layout can be described as verified.
No default branch, Production alias, deployment domain, or PR merge was changed.
