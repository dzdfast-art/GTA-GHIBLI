#!/usr/bin/env bash
# Read-only recovery of historical Vercel deployment source files.
# Requires VERCEL_TOKEN in the environment; never prints or persists the token.
set -Eeuo pipefail
umask 077

: "${VERCEL_TOKEN:?Missing VERCEL_TOKEN secret}"
TEAM_ID='team_kAEjHRBfVSyv2XLzosK1VR3v'
OUT_DIR="${PWD}/vercel-game-asset-recovery"
mkdir -p "$OUT_DIR"
trap 'unset VERCEL_TOKEN' EXIT

for cmd in curl jq base64 sha1sum sha256sum awk wc head sleep mktemp; do
  command -v "$cmd" >/dev/null 2>&1 || {
    printf 'Missing required command: %s\n' "$cmd" >&2
    exit 2
  }
done

printf 'GTA-GHIBLI historical game-asset.js recovery\n'
printf 'Read-only Vercel API retrieval; no GitHub/Vercel project settings or deployments are changed.\n'

# Label|UTC deployment time|deployment ID|Vercel file UID (expected SHA-1)
versions=(
  'earliest-signed-url|2026-12-09T15:15:07Z|dpl_9gkpEUjqa4rQnkF362xMNUSGNVXw|19cd43823d42a59fe0a4a35399620f6fb98b655f'
  'streaming-get-v2|2026-12-09T15:25:15Z|dpl_BqFfUetZuEc73uRi8Dg1uspquAWq|569ddeb3fedd3fcbb17002970f9b53dbcb40d519'
  'streaming-get-v3|2026-12-09T15:27:20Z|dpl_DxVDXgk2hPcDmE9rG3FCgWY5zug3|a77bec45a55fd2b740f05dfa0dcdcf6a78080d63'
  'production-current|2026-12-09T15:34:24Z|dpl_6SaWQZ2X7tzKvErtmyCugZG1M9Mj|d83f6bafe93bec27b656aca15913ade71adbfae5'
)

manifest="$OUT_DIR/recovery-manifest.csv"
printf 'label,created_utc,deployment_id,expected_sha1,actual_sha1,sha256,bytes,status,file\n' > "$manifest"
verified=0
failed=0

for item in "${versions[@]}"; do
  IFS='|' read -r label created deployment file_id <<< "$item"
  api_url="https://api.vercel.com/v8/deployments/${deployment}/files/${file_id}?teamId=${TEAM_ID}"
  json_tmp="$(mktemp "$OUT_DIR/.response.XXXXXX")"
  bin_tmp="$(mktemp "$OUT_DIR/.source.XXXXXX")"
  header_tmp="$(mktemp "$OUT_DIR/.headers.XXXXXX")"
  final_file="$OUT_DIR/game-asset-${label}.js"
  http_code=''
  printf 'Fetching %s ...\n' "$label"

  for attempt in 1 2 3 4; do
    http_code="$(printf 'header = "Authorization: Bearer %s"\nheader = "Accept: application/json"\n' "$VERCEL_TOKEN" \
      | curl --config - --silent --show-error --output "$json_tmp" --dump-header "$header_tmp" --write-out '%{http_code}' "$api_url" || true)"
    case "$http_code" in
      200) break ;;
      429|500|502|503|504|'')
        if [[ "$attempt" -lt 4 ]]; then
          delay=$((attempt * 2))
          printf '  API returned %s; retrying in %ss (%s/4)\n' "${http_code:-network error}" "$delay" "$attempt"
          sleep "$delay"
        fi
        ;;
      *) break ;;
    esac
  done

  if [[ "$http_code" != '200' ]]; then
    api_message="$(jq -r '.error.message // .error // .message // empty' "$json_tmp" 2>/dev/null | head -c 300 || true)"
    printf '%s,%s,%s,%s,,,,,API_HTTP_%s,\n' "$label" "$created" "$deployment" "$file_id" "${http_code:-UNKNOWN}" >> "$manifest"
    printf 'FAILED | %s | HTTP %s%s\n' "$label" "${http_code:-unknown}" "${api_message:+ | $api_message}" >&2
    ((failed+=1))
    rm -f "$json_tmp" "$bin_tmp" "$header_tmp"
    continue
  fi

  if ! jq -er 'if (.data | type) == "string" then .data elif (.content | type) == "string" then .content else error("missing Base64 data/content string") end' "$json_tmp" \
      | base64 --decode > "$bin_tmp" 2>/dev/null; then
    printf '%s,%s,%s,%s,,,,,INVALID_BASE64_RESPONSE,\n' "$label" "$created" "$deployment" "$file_id" >> "$manifest"
    printf 'FAILED | %s | response was not complete valid Base64 JSON\n' "$label" >&2
    ((failed+=1))
    rm -f "$json_tmp" "$bin_tmp" "$header_tmp"
    continue
  fi

  actual_sha="$(sha1sum "$bin_tmp" | awk '{print tolower($1)}')"
  actual_sha256="$(sha256sum "$bin_tmp" | awk '{print tolower($1)}')"
  bytes="$(wc -c < "$bin_tmp" | tr -d '[:space:]')"

  if [[ "$bytes" -gt 0 && "$actual_sha" == "${file_id,,}" ]]; then
    mv "$bin_tmp" "$final_file"
    printf '%s,%s,%s,%s,%s,%s,%s,VERIFIED,%s\n' \
      "$label" "$created" "$deployment" "$file_id" "$actual_sha" "$actual_sha256" "$bytes" "$(basename "$final_file")" >> "$manifest"
    printf 'VERIFIED | %s | %s bytes | SHA1 %s\n' "$(basename "$final_file")" "$bytes" "$actual_sha"
    ((verified+=1))
  else
    printf '%s,%s,%s,%s,%s,%s,%s,SHA1_MISMATCH,\n' \
      "$label" "$created" "$deployment" "$file_id" "$actual_sha" "$actual_sha256" "$bytes" >> "$manifest"
    printf 'REJECTED | %s | expected SHA1 %s, got %s; file not accepted\n' "$label" "$file_id" "$actual_sha" >&2
    ((failed+=1))
  fi

  rm -f "$json_tmp" "$bin_tmp" "$header_tmp"
done

printf '\nVerified files: %s / %s\n' "$verified" "${#versions[@]}"
printf 'Failed or unverified: %s\n' "$failed"
printf 'Manifest: %s\n' "$manifest"

# Do not declare recovery complete unless all four versions passed the SHA-1 check.
[[ "$verified" -eq "${#versions[@]}" ]]
