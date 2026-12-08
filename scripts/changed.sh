#!/usr/bin/env bash
# Prints the apps whose latest release differs from the published repository
# (versions.json on the site) and exits 0 when at least one did, 1 when none.
# A missing or unreadable versions.json counts as everything changed.
#
# Needs: gh (authenticated, or GH_TOKEN), jq, curl. Env: BASE_URL (default the
# GitHub Pages URL).

set -euo pipefail

cd "$(dirname "$0")/.."

BASE_URL=${BASE_URL:-https://m0rf30.github.io/flatpak}

published=$(curl -fsSL "$BASE_URL/versions.json" 2>/dev/null || echo '{}')
jq -e 'type == "object"' >/dev/null <<<"$published" || published='{}'

changed=0
while read -r app; do
  id=$(jq -r .id <<<"$app")
  src=$(jq -r .repo <<<"$app")
  tag=$(gh release view -R "$src" --json tagName --jq .tagName)
  have=$(jq -r --arg id "$id" '.[$id] // ""' <<<"$published")
  if [ "$tag" != "$have" ]; then
    echo "$id: ${have:-none} → $tag"
    changed=1
  fi
done < <(jq -c '.[]' apps.json)

[ "$changed" = 1 ]
