#!/usr/bin/env bash
# Finalize an EXISTING uploaded draft from the exact local universal artifacts.
# Usage: bash scripts/finalize-local-release.sh VERSION RELEASE_ID CANDIDATE_SHA MAIN_BEFORE_SHA
# No build, upload, clobber, force-push, or cleanup. Safe to resume a partial publish.
set -euo pipefail
fail(){ echo "STOP: $*" >&2; exit 1; }
[[ $# == 4 ]] || fail 'Usage: VERSION RELEASE_ID CANDIDATE_SHA MAIN_BEFORE_SHA'
VERSION="$1"; ID="$2"; CANDIDATE="$3"; MAIN_BEFORE="$4"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Invalid version'
[[ "$ID" =~ ^[0-9]+$ ]] || fail 'Invalid release ID'
[[ "$CANDIDATE" =~ ^[0-9a-f]{40}$ && "$MAIN_BEFORE" =~ ^[0-9a-f]{40}$ ]] || fail 'Invalid SHA'
[[ "${AIO_OWNER_RELEASE_APPROVED:-}" == '1' && "${AIO_DISTRIBUTION_RIGHTS_CONFIRMED:-}" == '1' ]] || fail 'Explicit owner and distribution-rights approval required'
command -v gh >/dev/null || fail 'GitHub CLI missing'
command -v python3 >/dev/null || fail 'Python3 missing'
REPO='olivergiangvu/aiostreams-alfred-addon'
TAG="v$VERSION"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ "$(git -C "$ROOT" rev-parse HEAD)" == "$CANDIDATE" ]] || fail 'Local checkout moved'
[[ -z "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]] || fail 'Tracked source modified'
[[ "$(gh repo view "$REPO" --json nameWithOwner --jq .nameWithOwner)" == "$REPO" ]] || fail 'Wrong repository'
[[ "$(gh api "repos/$REPO/git/ref/heads/release/$VERSION" --jq .object.sha)" == "$CANDIDATE" ]] || fail 'Release branch moved'
[[ "$(gh api "repos/$REPO/compare/$MAIN_BEFORE...$CANDIDATE" --jq .status)" == ahead ]] || fail 'Release source is not a fast-forward'
cd "$ROOT/dist/$VERSION" || fail 'Universal assets not found'
FILES=("AIOStreams-Addon-$VERSION.alfredworkflow" BUILD-INFO.txt RELEASE-NOTES.md SHA256SUMS.txt THIRD-PARTY-NOTICES.md)
[[ "$(find . -maxdepth 1 -type f | wc -l | tr -d ' ')" == 5 ]] || fail 'Unexpected local inventory'
for f in "${FILES[@]}"; do [[ -s "$f" ]] || fail "Missing $f"; done
shasum -a 256 -c SHA256SUMS.txt
grep -Fx "Version: $VERSION" BUILD-INFO.txt
grep -Fx "Source commit: $CANDIDATE" BUILD-INFO.txt
grep -Fx 'Architectures: arm64, x86_64' BUILD-INFO.txt
REMOTE="$(gh api "repos/$REPO/releases/$ID")"
RELEASE_JSON="$REMOTE" python3 - "$TAG" "$CANDIDATE" "${FILES[@]}" <<'PY'
import hashlib,json,os,plistlib,struct,sys,zipfile
tag,commit,*names=sys.argv[1:]
release=json.loads(os.environ['RELEASE_JSON'])
def require(condition, message):
    if not condition:
        sys.exit('STOP: '+message)
require(release['tag_name']==tag and release['target_commitish']==commit and release['prerelease'] is False, 'Release metadata mismatch')
assets=release['assets']
require(len(assets)==len(names)==5, 'Remote asset count mismatch')
by_name={asset['name']:asset for asset in assets}
require(set(by_name)==set(names), 'Remote asset names mismatch')
for name in names:
    content=open(name,'rb').read()
    require(by_name[name]['state']=='uploaded', 'Asset not uploaded: '+name)
    require(by_name[name]['size']==len(content), 'Asset size mismatch: '+name)
    require(by_name[name]['digest']=='sha256:'+hashlib.sha256(content).hexdigest(), 'Asset digest mismatch: '+name)
    print('PASS remote asset',name)
with zipfile.ZipFile(names[0]) as archive:
    require(archive.testzip() is None, 'Corrupt workflow archive')
    require(plistlib.loads(archive.read('info.plist'))['version']==tag[1:], 'Workflow version mismatch')
    binary=archive.read('aio-preview')
    require(len(binary)>=8 and binary[:4]==bytes.fromhex('cafebabe'), 'Invalid universal binary')
    count=struct.unpack('>I',binary[4:8])[0]
    require(count==2 and len(binary)>=8+count*20, 'Invalid universal architecture table')
    arch={struct.unpack('>I',binary[8+i*20:12+i*20])[0] for i in range(count)}
    require(arch=={0x01000007,0x0100000c}, 'Wrong universal architectures')
print('PASS exact universal package')
PY
MAIN_NOW="$(gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha)"
[[ "$MAIN_NOW" == "$MAIN_BEFORE" || "$MAIN_NOW" == "$CANDIDATE" ]] || fail 'main unexpectedly moved'
DRAFT="$(gh api "repos/$REPO/releases/$ID" --jq .draft)"
if [[ "$DRAFT" == true ]]; then
  [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]] || fail 'Draft with main already advanced: inspect'
  # gh --include writes the actual HTTP status line to stdout, even on HTTP errors.
  # An absent tag is the only acceptable failure; do not infer absence from exit code.
  if TAG_RESPONSE="$(gh api --include "repos/$REPO/git/ref/tags/$TAG" 2>/dev/null)"; then
    fail 'Tag already exists while draft'
  fi
  TAG_STATUS="${TAG_RESPONSE%%$'\n'*}"
  [[ "$TAG_STATUS" =~ ^HTTP/[0-9]+(\.[0-9]+)?[[:space:]]404([[:space:]]|$) ]] || fail 'Unable to verify tag absence (expected HTTP 404)'
  gh api --method PATCH "repos/$REPO/releases/$ID" -F draft=false -f make_latest=true --jq '{id,tag_name,draft,published_at}'
fi
[[ "$(gh api "repos/$REPO/releases/$ID" --jq .draft)" == false ]] || fail 'Release not public'
[[ "$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq .object.sha)" == "$CANDIDATE" ]] || fail 'Tag mismatch'
MAIN_NOW="$(gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha)"
if [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]]; then
  gh api --method PATCH "repos/$REPO/git/refs/heads/main" -f sha="$CANDIDATE" -F force=false --jq .object.sha
elif [[ "$MAIN_NOW" != "$CANDIDATE" ]]; then fail 'Unexpected main'; fi
[[ "$(gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha)" == "$CANDIDATE" ]] || fail 'Main verification failed'
[[ "$(gh api "repos/$REPO/releases/latest" --jq .tag_name)" == "$TAG" ]] || fail 'Latest mismatch'
[[ "$(gh api "repos/$REPO/releases/$ID" --jq '.assets|length')" == 5 ]] || fail 'Asset inventory moved'
echo "SUCCESS: https://github.com/$REPO/releases/tag/$TAG"
