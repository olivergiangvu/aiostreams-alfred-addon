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
assert release['tag_name']==tag and release['target_commitish']==commit and not release['prerelease']
assets=release['assets']
assert len(assets)==len(names)==5
by_name={asset['name']:asset for asset in assets}
assert set(by_name)==set(names)
for name in names:
    content=open(name,'rb').read()
    assert by_name[name]['state']=='uploaded'
    assert by_name[name]['size']==len(content)
    assert by_name[name]['digest']=='sha256:'+hashlib.sha256(content).hexdigest()
    print('PASS remote asset',name)
with zipfile.ZipFile(names[0]) as archive:
    assert archive.testzip() is None
    assert plistlib.loads(archive.read('info.plist'))['version']==tag[1:]
    binary=archive.read('aio-preview')
    assert binary[:4]==bytes.fromhex('cafebabe')
    count=struct.unpack('>I',binary[4:8])[0]
    arch={struct.unpack('>I',binary[8+i*20:12+i*20])[0] for i in range(count)}
    assert arch=={0x01000007,0x0100000c}
print('PASS exact universal package')
PY
MAIN_NOW="$(gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha)"
[[ "$MAIN_NOW" == "$MAIN_BEFORE" || "$MAIN_NOW" == "$CANDIDATE" ]] || fail 'main unexpectedly moved'
DRAFT="$(gh api "repos/$REPO/releases/$ID" --jq .draft)"
if [[ "$DRAFT" == true ]]; then
  [[ "$MAIN_NOW" == "$MAIN_BEFORE" ]] || fail 'Draft with main already advanced: inspect'
  if gh api "repos/$REPO/git/ref/tags/$TAG" >/dev/null 2>&1; then fail 'Tag already exists while draft'; fi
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
