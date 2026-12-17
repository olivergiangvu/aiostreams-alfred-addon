#!/usr/bin/env bash
# Only the explicit promotion branch runs this script. No build commands.
set -euo pipefail
: "${GITHUB_REPOSITORY:?}" "${GITHUB_REF:?}" "${GITHUB_SHA:?}" "${GH_TOKEN:?}"
version=${GITHUB_REF#refs/heads/promote/}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
test "$GITHUB_REF" = "refs/heads/promote/$version"
approval="docs/release-approvals/$version.json"
jq -e --arg v "$version" '.version == $v and .owner_approved == true and (.candidate_sha | test("^[0-9a-f]{40}$")) and (.main_before | test("^[0-9a-f]{40}$")) and (.run_id | type == "number") and (.artifact_id | type == "number") and (.artifact_digest | test("^sha256:[0-9a-f]{64}$")) and (.installer_sha256 | test("^[0-9a-f]{64}$"))' "$approval" >/dev/null
candidate=$(jq -r .candidate_sha "$approval")
before=$(jq -r .main_before "$approval")
run=$(jq -r .run_id "$approval")
artifact=$(jq -r .artifact_id "$approval")
digest=$(jq -r .artifact_digest "$approval")
installer_sha=$(jq -r .installer_sha256 "$approval")
repo="$GITHUB_REPOSITORY"
tag="v$version"
name="aiostreams-addon-$version-candidate"
installer="AIOStreams-Addon-$version.alfredworkflow"
# Promotion commit is a direct child of the frozen candidate.
gh api "repos/$repo/commits/$GITHUB_SHA" | jq -e --arg sha "$candidate" '(.parents | length) == 1 and .parents[0].sha == $sha' >/dev/null
test "$(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha)" = "$before"
test "$(gh api "repos/$repo/git/ref/heads/release/$version" --jq .object.sha)" = "$candidate"
test "$(gh api "repos/$repo/compare/$before...$candidate" --jq .status)" = ahead
gh api "repos/$repo/actions/runs/$run" | jq -e --arg sha "$candidate" --arg branch "release/$version" '.head_sha == $sha and .head_branch == $branch and .status == "completed" and .conclusion == "success" and .path == ".github/workflows/build-stable.yml" and (.event == "push" or .event == "workflow_dispatch")' >/dev/null
gh api "repos/$repo/actions/artifacts/$artifact" | jq -e --arg name "$name" --arg digest "$digest" --arg sha "$candidate" --argjson run "$run" '.name == $name and .digest == $digest and .expired == false and .workflow_run.id == $run and .workflow_run.head_sha == $sha' >/dev/null
# Download the immutable exact run artifact; the accepted installer hash
# and all individual asset checksums must match before public release.
# Match the actual archive bytes to the immutable artifact ID and digest.
gh api "repos/$repo/actions/artifacts/$artifact/zip" > candidate.zip
test "sha256:$(sha256sum candidate.zip | cut -d' ' -f1)" = "$digest"
python3 - "$installer" <<'PY'
import sys
from pathlib import Path
from zipfile import ZipFile
expected = {sys.argv[1], "SHA256SUMS.txt", "BUILD-INFO.txt", "THIRD-PARTY-NOTICES.md", "RELEASE-NOTES.md"}
with ZipFile("candidate.zip") as archive:
    if len(archive.namelist()) != len(expected) or set(archive.namelist()) != expected:
        raise SystemExit("Unexpected candidate archive entries")
    if archive.testzip() is not None:
        raise SystemExit("Corrupt candidate archive")
    target = Path("release-files")
    target.mkdir()
    for name in expected:
        (target / name).write_bytes(archive.read(name))
PY
cd release-files
test "$(find . -maxdepth 1 -type f | wc -l | tr -d ' ')" = 5
grep -Fx "Version: $version" BUILD-INFO.txt
grep -Fx "Source commit: $candidate" BUILD-INFO.txt
grep -Fx "$installer_sha  $installer" SHA256SUMS.txt
test "$(sha256sum "$installer" | cut -d' ' -f1)" = "$installer_sha"
test "$(wc -l < SHA256SUMS.txt | tr -d ' ')" = 4
for file in "$installer" BUILD-INFO.txt THIRD-PARTY-NOTICES.md RELEASE-NOTES.md; do
  test -s "$file"
  grep -E "^[0-9a-f]{64}  " SHA256SUMS.txt | cut -c67- | grep -Fx "$file"
done
sha256sum -c SHA256SUMS.txt
# Fail closed on existing releases/tags; never overwrite an immutable asset.
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1 || gh api "repos/$repo/git/ref/tags/$tag" >/dev/null 2>&1; then
  echo "Release/tag already exists; inspect before retrying." >&2
  exit 1
fi
gh release create "$tag" --repo "$repo" --target "$candidate" --draft --title "AIOStreams Add-on v$version" --notes-file RELEASE-NOTES.md
gh release upload "$tag" --repo "$repo" "$installer" SHA256SUMS.txt BUILD-INFO.txt THIRD-PARTY-NOTICES.md RELEASE-NOTES.md
release_id=$(gh api "repos/$repo/releases" --jq ".[] | select(.tag_name == \"$tag\") | .id")
test -n "$release_id"
assets=$(gh api "repos/$repo/releases/$release_id/assets")
test "$(jq length <<< "$assets")" = 5
for file in "$installer" SHA256SUMS.txt BUILD-INFO.txt THIRD-PARTY-NOTICES.md RELEASE-NOTES.md; do
  hash=$(sha256sum "$file" | cut -d' ' -f1)
  jq -e --arg n "$file" --arg d "sha256:$hash" 'any(.[]; .name == $n and .digest == $d and .state == "uploaded")' <<< "$assets" >/dev/null
done
test "$(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha)" = "$before"
test "$(gh api "repos/$repo/git/ref/heads/release/$version" --jq .object.sha)" = "$candidate"
gh release edit "$tag" --repo "$repo" --draft=false --latest
test "$(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha)" = "$candidate"
gh api --method PATCH "repos/$repo/git/refs/heads/main" -f sha="$candidate" -F force=false --jq .object.sha
