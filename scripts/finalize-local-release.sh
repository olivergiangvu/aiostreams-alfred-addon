#!/usr/bin/env bash
# Finalize an EXISTING uploaded draft from separately approved universal artifacts.
# Usage: VERSION RELEASE_ID CANDIDATE_SHA MAIN_BEFORE_SHA APPROVED_INSTALLER_SHA256 APPROVED_MANIFEST_SHA256
# No build, upload, clobber, force-push or cleanup. Safe to resume an interrupted publication.
set -euo pipefail
fail(){ echo "STOP: $*" >&2; exit 1; }
[[ $# == 6 ]] || fail 'Usage: VERSION RELEASE_ID CANDIDATE_SHA MAIN_BEFORE_SHA APPROVED_INSTALLER_SHA256 APPROVED_MANIFEST_SHA256'
VERSION="$1"; ID="$2"; CANDIDATE="$3"; MAIN_BEFORE="$4"; INSTALLER_SHA="$5"; MANIFEST_SHA="$6"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Invalid version'
[[ "$ID" =~ ^[1-9][0-9]*$ ]] || fail 'Invalid release ID'
[[ "$CANDIDATE" =~ ^[0-9a-f]{40}$ && "$MAIN_BEFORE" =~ ^[0-9a-f]{40}$ ]] || fail 'Invalid SHA'
[[ "$INSTALLER_SHA" =~ ^[0-9a-f]{64}$ && "$MANIFEST_SHA" =~ ^[0-9a-f]{64}$ ]] || fail 'Invalid approved SHA256'
[[ "${AIO_OWNER_RELEASE_APPROVED:-}" == '1' && "${AIO_DISTRIBUTION_RIGHTS_CONFIRMED:-}" == '1' ]] || fail 'Explicit owner and distribution-rights approval required'
command -v gh >/dev/null || fail 'GitHub CLI missing'
command -v python3 >/dev/null || fail 'Python3 missing'
REPO='olivergiangvu/aiostreams-alfred-addon'
TAG="v$VERSION"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HEAD_SHA="$(git -C "$ROOT" rev-parse HEAD)" || fail 'Unable to verify source'
[[ "$HEAD_SHA" == "$CANDIDATE" ]] || fail 'Local checkout moved'
STATUS="$(git -C "$ROOT" status --porcelain)" || fail 'Unable to verify worktree'
[[ -z "$STATUS" ]] || fail 'Local checkout modified'
REPO_NAME="$(gh repo view "$REPO" --json nameWithOwner --jq .nameWithOwner)" || fail 'Unable to verify repository'
[[ "$REPO_NAME" == "$REPO" ]] || fail 'Wrong repository'
verify_source(){
  local sha
  sha="$(gh api "repos/$REPO/git/ref/heads/release/$VERSION" --jq .object.sha)" || fail 'Release branch lookup failed'
  [[ "$sha" == "$CANDIDATE" ]] || fail 'Release branch moved'
}
verify_tag(){
  local sha
  sha="$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq .object.sha)" || fail 'Tag lookup failed'
  [[ "$sha" == "$CANDIDATE" ]] || fail 'Tag mismatch'
}
verify_latest(){
  local latest
  latest="$(gh api "repos/$REPO/releases/latest" --jq '[.id, .tag_name] | @tsv')" || fail 'Latest release lookup failed'
  [[ "$latest" == "$ID"$'\t'"$TAG" ]] || fail 'Latest release ID or tag mismatch'
}
main_now(){ gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha; }
verify_assets(){
  gh api "repos/$REPO/releases/$ID" | python3 "$ROOT/scripts/verify-local-release.py" \
    "$VERSION" "$CANDIDATE" "$INSTALLER_SHA" "$MANIFEST_SHA" --release-id "$ID" --state "$1"
}
verify_source
COMPARE="$(gh api "repos/$REPO/compare/$MAIN_BEFORE...$CANDIDATE" --jq .status)" || fail 'Unable to verify ancestry'
[[ "$COMPARE" == ahead ]] || fail 'Release source is not a fast-forward'
STATE="$(verify_assets any)" || fail 'Initial release verification failed'
MAIN_NOW="$(main_now)"
[[ "$MAIN_NOW" == "$MAIN_BEFORE" || "$MAIN_NOW" == "$CANDIDATE" ]] || fail 'main unexpectedly moved'
if [[ "$STATE" == draft ]]; then
  [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]] || fail 'Draft with main already advanced: inspect'
  # Only explicit HTTP 404 means no Git tag. API/rate/auth/network errors fail closed.
  if TAG_RESPONSE="$(gh api --include "repos/$REPO/git/ref/tags/$TAG" 2>/dev/null)"; then
    fail 'Tag already exists while draft'
  fi
  TAG_STATUS="${TAG_RESPONSE%%$'\n'*}"
  [[ "$TAG_STATUS" =~ ^HTTP/[0-9]+(\.[0-9]+)?[[:space:]]404([[:space:]]|$) ]] || fail 'Unable to verify tag absence (expected HTTP 404)'
  verify_source
  MAIN_NOW="$(main_now)" || fail 'Main lookup failed'
  [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]] || fail 'main moved before publication'
  STATE="$(verify_assets draft)" || fail 'Draft verification failed'
  [[ "$STATE" == draft ]] || fail 'Unexpected draft state'
  gh api --method PATCH "repos/$REPO/releases/$ID" -F draft=false -f make_latest=true --jq '{id,tag_name,draft,published_at}'
elif [[ "$STATE" != public ]]; then
  fail 'Unexpected release state'
fi
# Verify all five exact bytes again AFTER public transition, BEFORE changing main.
STATE="$(verify_assets public)" || fail 'Public asset verification failed; main not advanced'
[[ "$STATE" == public ]] || fail 'Unexpected public state'
verify_tag
verify_latest
verify_source
MAIN_NOW="$(main_now)"
if [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]]; then
  gh api --method PATCH "repos/$REPO/git/refs/heads/main" -f sha="$CANDIDATE" -F force=false --jq .object.sha
elif [[ "$MAIN_NOW" != "$CANDIDATE" ]]; then fail 'Unexpected main'; fi
MAIN_NOW="$(main_now)" || fail 'Main lookup failed'
[[ "$MAIN_NOW" == "$CANDIDATE" ]] || fail 'Main verification failed'
verify_source
verify_tag
verify_latest
STATE="$(verify_assets public)" || fail 'Final public asset verification failed'
[[ "$STATE" == public ]] || fail 'Unexpected final release state'
echo "SUCCESS: https://github.com/$REPO/releases/tag/$TAG"
