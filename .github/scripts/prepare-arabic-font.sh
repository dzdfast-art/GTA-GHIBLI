#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FONT_DIR="$ROOT/assets/fonts"
FONT_PATH="$FONT_DIR/NotoSansArabic.ttf"
LICENSE_PATH="$FONT_DIR/OFL.txt"

# Pin both files to a specific verified Google Fonts repository commit.
FONT_URL="https://raw.githubusercontent.com/google/fonts/1179807583d55291a13604e30b6affd988d08bb4/ofl/notosansarabic/NotoSansArabic%5Bwdth%2Cwght%5D.ttf"
FONT_BLOB_SHA="f1d01edce4ebaedcbe9a06fc75fec07b304ec3df"
LICENSE_URL="https://raw.githubusercontent.com/google/fonts/1179807583d55291a13604e30b6affd988d08bb4/ofl/notosansarabic/OFL.txt"
LICENSE_BLOB_SHA="14c589f6384505ede3f8e52627d397513af3662d"

mkdir -p "$FONT_DIR"

# Keep local checkouts self-contained after the first preparation.
# On CI, the assets are fetched only when the repository does not already contain them.
if [[ ! -s "$FONT_PATH" ]]; then
  curl --fail --location --silent --show-error --retry 3 --retry-delay 2 \
    --connect-timeout 20 --max-time 180 "$FONT_URL" --output "$FONT_PATH"
fi
if [[ ! -s "$LICENSE_PATH" ]]; then
  curl --fail --location --silent --show-error --retry 3 --retry-delay 2 \
    --connect-timeout 20 --max-time 60 "$LICENSE_URL" --output "$LICENSE_PATH"
fi

actual_font_sha="$(git -C "$ROOT" hash-object "$FONT_PATH")"
actual_license_sha="$(git -C "$ROOT" hash-object "$LICENSE_PATH")"

if [[ "$actual_font_sha" != "$FONT_BLOB_SHA" ]]; then
  echo "Arabic font Git blob hash mismatch: expected $FONT_BLOB_SHA, got $actual_font_sha" >&2
  exit 1
fi
if [[ "$actual_license_sha" != "$LICENSE_BLOB_SHA" ]]; then
  echo "Arabic font license Git blob hash mismatch: expected $LICENSE_BLOB_SHA, got $actual_license_sha" >&2
  exit 1
fi

echo "ARABIC_FONT=Google Fonts Noto Sans Arabic (OFL-1.1)"
echo "ARABIC_FONT_GIT_BLOB=$actual_font_sha"
echo "ARABIC_FONT_SHA256=$(sha256sum "$FONT_PATH" | awk '{print $1}')"
echo "ARABIC_FONT_LICENSE_GIT_BLOB=$actual_license_sha"
test -s "$FONT_PATH"
test -s "$LICENSE_PATH"
