#!/usr/bin/env bash
# Rebuilds the whole Flatpak repository from the latest release bundles of every
# app in apps.json, signs it, and writes the static site into $OUT (default: site/).
#
# Stateless by design: every run starts from an empty OSTree repo, so the
# published repo only ever holds the latest commit of each ref. Clients update
# fine without history; static deltas are generated from scratch.
#
# Needs: flatpak, gh (authenticated, or GH_TOKEN), jq, gpg with the signing key
# imported. Env: GPG_KEY_ID (required), BASE_URL (default the GitHub Pages URL),
# ARCHES (default "x86_64 aarch64"), OUT (default site).

set -euo pipefail

cd "$(dirname "$0")/.."

: "${GPG_KEY_ID:?set GPG_KEY_ID to the signing key}"
BASE_URL=${BASE_URL:-https://m0rf30.github.io/flatpak}
ARCHES=${ARCHES:-x86_64 aarch64}
OUT=${OUT:-site}
REMOTE=m0rf30
RUNTIME_REPO=https://dl.flathub.org/repo/flathub.flatpakrepo

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

rm -rf "$OUT"
mkdir -p "$OUT"
repo="$OUT/repo"
ostree init --repo="$repo" --mode=archive-z2

pubkey=$(gpg --export "$GPG_KEY_ID" | base64 -w0)
[ -n "$pubkey" ] || { echo "no public key for $GPG_KEY_ID" >&2; exit 1; }

jq -c '.[]' apps.json | while read -r app; do
  id=$(jq -r .id <<<"$app")
  src=$(jq -r .repo <<<"$app")
  pattern=$(jq -r .asset <<<"$app")
  tag=$(gh release view -R "$src" --json tagName --jq .tagName)
  echo "→ $id $tag ($src)"
  printf '%s\t%s\n' "$id" "$tag" >>"$work/versions"
  for arch in $ARCHES; do
    dir="$work/$id/$arch"
    mkdir -p "$dir"
    if ! gh release download "$tag" -R "$src" -D "$dir" -p "${pattern//\{arch\}/$arch}"; then
      echo "  no $arch bundle, skipping"
      continue
    fi
    for bundle in "$dir"/*.flatpak; do
      echo "  importing $(basename "$bundle")"
      flatpak build-import-bundle --gpg-sign="$GPG_KEY_ID" "$repo" "$bundle"
    done
  done
done

flatpak build-update-repo \
  --title="M0Rf30" \
  --comment="Flatpak apps by M0Rf30" \
  --homepage="https://github.com/M0Rf30/flatpak" \
  --default-branch=stable \
  --gpg-sign="$GPG_KEY_ID" \
  --generate-static-deltas \
  --prune \
  "$repo"

cat >"$OUT/$REMOTE.flatpakrepo" <<EOF
[Flatpak Repo]
Title=M0Rf30
Comment=Flatpak apps by M0Rf30
Url=$BASE_URL/repo/
Homepage=https://github.com/M0Rf30/flatpak
GPGKey=$pubkey
EOF

# One .flatpakref per app, using the branch actually in the repo (x86_64 first).
rows=""
for ref in $(ostree refs --repo="$repo" | grep '^app/' | sort -u); do
  IFS=/ read -r _ id arch branch <<<"$ref"
  [ -f "$OUT/$id.flatpakref" ] && continue
  cat >"$OUT/$id.flatpakref" <<EOF
[Flatpak Ref]
Name=$id
Branch=$branch
Url=$BASE_URL/repo/
SuggestRemoteName=$REMOTE
RuntimeRepo=$RUNTIME_REPO
IsRuntime=false
GPGKey=$pubkey
EOF
  rows+="<li><a href=\"$id.flatpakref\">$id</a> <code>flatpak install --user $BASE_URL/$id.flatpakref</code></li>"
done

# The release tag of each app in this build: the workflow compares it with the latest
# releases to rebuild only when one moved (scripts/changed.sh).
jq -Rn '[inputs | split("\t") | {(.[0]): .[1]}] | add // {}' <"$work/versions" \
  >"$OUT/versions.json"

touch "$OUT/.nojekyll"
cat >"$OUT/index.html" <<EOF
<!doctype html>
<meta charset="utf-8">
<title>M0Rf30 Flatpak repository</title>
<h1>M0Rf30 Flatpak repository</h1>
<p>Add the repository once:</p>
<pre>flatpak remote-add --user --if-not-exists $REMOTE $BASE_URL/$REMOTE.flatpakrepo</pre>
<p>Apps:</p>
<ul>$rows</ul>
EOF

echo "✓ site in $OUT"
