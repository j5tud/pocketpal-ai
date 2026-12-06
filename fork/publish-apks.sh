#!/usr/bin/env bash
# Uploads the APKs of the last local build (fork/out/, current HEAD) as a
# pre-release of the PRIVATE repo, so the phone can download them directly.
#
#   ./fork/publish-apks.sh            # publish
#   ./fork/publish-apks.sh --draft    # draft release (only visible in the repo's release list to you)
#
# Needs gh logged in once (gh auth login) with access to the repo.
# Refuses a public repo: the APKs are signed with the debug keystore in this repo.
set -euo pipefail

REPO="${PP_RELEASE_REPO:-FenrisSulfr/pocketpal-vulkan}"
DRAFT=()
[ "${1:-}" = "--draft" ] && DRAFT=(--draft)

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
SHA="$(git rev-parse --short HEAD)"
FULL_SHA="$(git rev-parse HEAD)"
BRANCH="$(git rev-parse --abbrev-ref HEAD)"

shopt -s nullglob
APKS=(fork/out/pocketpal-vulkan-"$SHA"-f16off-*.apk)
[ ${#APKS[@]} -gt 0 ] || { echo "No APKs for $SHA in fork/out/. Run ./fork/build-local.sh first."; exit 1; }

command -v gh >/dev/null || { echo "gh missing: source ~/.local/pocketpal-build/env.sh (or install GitHub CLI)"; exit 1; }
PRIVATE="$(gh api "repos/$REPO" --jq .private 2>/dev/null)" || { echo "Cannot read $REPO (gh auth login? repo name?)"; exit 1; }
[ "$PRIVATE" = "true" ] || { echo "$REPO is not private, refusing to upload"; exit 1; }

# The release points at the built commit, so it must exist on GitHub.
gh api "repos/$REPO/commits/$FULL_SHA" --silent 2>/dev/null || { echo "Commit $SHA is not in $REPO yet: push the branch first."; exit 1; }

TAG="build-$(date +%Y%m%d-%H%M)-$SHA"
NOTES="$(mktemp)"
trap 'rm -f "$NOTES"' EXIT
{
  echo "Local build of \`$BRANCH\` at \`$SHA\`."
  echo
  LOG="fork/out/build-$SHA.log"
  [ -f "$LOG" ] && grep -m1 "Shader features ON" "$LOG" | sed 's/^== /- /'
  echo
  echo "| APK | Size | SHA-256 |"
  echo "|---|---|---|"
  for apk in "${APKS[@]}"; do
    echo "| $(basename "$apk") | $(du -h "$apk" | cut -f1) | \`$(sha256sum "$apk" | cut -c1-16)…\` |"
  done
  echo
  echo "Install the variants one after the other over the existing app (same package, models stay). See fork/docs/ABNAHME.md."
} > "$NOTES"

echo "== $REPO: pre-release $TAG with ${#APKS[@]} APK(s)"
gh release create "$TAG" "${APKS[@]}" --repo "$REPO" --prerelease "${DRAFT[@]}" --target "$FULL_SHA" --title "Build $SHA ($(date +%Y-%m-%d))" --notes-file "$NOTES"

# Delete local copies only after GitHub reports every APK with the same size.
if [ ${#DRAFT[@]} -gt 0 ]; then
  echo "== Draft: local APKs kept"
  exit 0
fi
UPLOADED="$(gh api "repos/$REPO/releases/tags/$TAG" --jq '.assets[] | "\(.name) \(.size) \(.state)"')"
for apk in "${APKS[@]}"; do
  if grep -qx "$(basename "$apk") $(stat -c%s "$apk") uploaded" <<< "$UPLOADED"; then
    rm -f "$apk"
    echo "== verified and deleted locally: $(basename "$apk")"
  else
    echo "== NOT verified, kept: $apk"
  fi
done
echo "== Release: https://github.com/$REPO/releases/tag/$TAG"
