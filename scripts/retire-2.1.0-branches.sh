#!/usr/bin/env bash
# Audited branch retirement for Stable 2.1.0; no release tags or assets modified.
set -euo pipefail
mode=${1:---dry-run}
case "$mode" in --dry-run|--apply) ;; *) echo "Usage: $0 [--dry-run|--apply]" >&2; exit 2;; esac
cd "${AIO_REPO_DIR:-$HOME/Developer/aiostreams-alfred-addon}"
case "$(git remote get-url origin)" in
  https://github.com/olivergiangvu/aiostreams-alfred-addon|https://github.com/olivergiangvu/aiostreams-alfred-addon.git|git@github.com:olivergiangvu/aiostreams-alfred-addon.git|ssh://git@github.com/olivergiangvu/aiostreams-alfred-addon.git) ;;
  *) echo "Unexpected origin; stopping." >&2; exit 1;;
esac
test -z "$(git status --porcelain)" || { echo "Working tree is dirty; stopping." >&2; exit 1; }
git fetch origin --prune
git merge-base --is-ancestor 7f87e2da6232b1106f217f71a6dfe19892e5c4b5 origin/main
main=$(git rev-parse origin/main)
# Require GitHub CLI to check that no open PR uses an audited branch.
command -v gh >/dev/null
test "$(gh pr list --repo olivergiangvu/aiostreams-alfred-addon --state open --limit 100 --json number --jq length)" = 0 || { echo "Open PRs exist; stopping." >&2; exit 1; }
remote=$(git ls-remote --heads origin)
leases=()
specs=()
retired=()
while read -r name sha archive; do
  actual=$(printf '%s\n' "$remote" | awk -v ref="refs/heads/$name" '$2==ref {print $1}')
  if [[ -z "$actual" ]]; then echo "Already absent: $name"; continue; fi
  test "$actual" = "$sha" || { echo "Branch changed since audit: $name" >&2; exit 1; }
  git cat-file -e "$sha^{commit}"
  if [[ "$archive" == "-" ]]; then
    git merge-base --is-ancestor "$sha" "$main" || { echo "Unmerged branch: $name" >&2; exit 1; }
  else
    existing=$(git ls-remote --tags origin "refs/tags/$archive" | awk '{print $1}')
    if [[ -n "$existing" ]]; then
      test "$existing" = "$sha" || { echo "Archive tag conflict: $archive" >&2; exit 1; }
    else
      leases+=("--force-with-lease=refs/tags/$archive:")
      specs+=("$sha:refs/tags/$archive")
    fi
  fi
  leases+=("--force-with-lease=refs/heads/$name:$sha")
  specs+=(":refs/heads/$name")
  retired+=("$name")
  printf 'Retire %s (%s)\n' "$name" "$sha"
done <<'AUDIT'
archive/pre-rc2-legacy ee30753aba8b6178c6df8f9c176f2ec4f31aebf6 -
develop e50243341f5982a1ec053bee6ff049b166241887 -
development-2.0 5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3 -
development-2.1 389ee85a38f9c493890bf9252728b9dc3781c21c -
feature/beta-0.1.0-cleanup f38df9cb14ed7ad5e59d13c1b876333800a9d24a -
feature/beta-0.1.0-favorites 63a1cb9ea9310ad5ac84b82f2e6b70b78bded5b4 -
feature/beta-0.1.0-navigation 005029aa3472d67047aefcdc745750402b15a2c9 -
feature/beta-0.1.0-onboarding 5564e2914957f5b2e1a4b5b656629c005d45d4e7 -
feature/beta-0.1.0-performance 8e34fca054df95f4db88d3f2cae97142339d13c4 -
feature/beta-0.1.0 efc905f7aba808c066935298298efc73e32c2c0f -
feature/jellyfin-foundation a0f3d5009c289ff7e6b6b89bf19598ec5eddefcc -
feature/preview-3.21-ux 736747912f29affac430adcb2668d29f5fd7c0dc -
feature/preview-3.22-navigation 48f5449838d10815e1179c822882327c55fc5c11 -
feature/preview-3.23-performance febd665683ae09b436fd132fdfaef05678ac0047 -
feature/preview-3.23.1-source-filter 06731c8345c8995a4d7e51e8aa7ea6360299aa1d -
feature/preview-3.24-hardening 99ae9208a122d2f2b143b8ace044f6a371ab96ab -
hotfix/2.0.1 0c10348c16b8306a1f1beac869432b374399ef83 -
hotfix/2.0.2 2118722d54cdb4d2989d86eed97c2c1376a26103 -
hotfix/2.0.3 eade3c4349b02420b8d6bce92aea51b33359c906 -
hotfix/2.0.4 834515bd155a1f7026eb6d04db718caa153c5199 -
promote/2.0.4 500b794249249252c9f50b40429999a6ce243933 archive/promote-2.0.4
promote/2.1.0 a713e6738effaab95f81ecb363359c082a74d818 archive/promote-2.1.0
release/0.1.0-rc.1 4dd02061b4769e58c261b14c9791858944333e35 -
release/0.1.0-rc.1.1 32e3cd06b7efcf27a4a867a4084cce7af092a02b -
release/0.1.0-rc.1.2 f63720c30e70df0a800fd026d4bfe759c9bc2b27 -
release/0.1.0-rc.1.3 ee30753aba8b6178c6df8f9c176f2ec4f31aebf6 -
release/0.1.0-rc.2 8c6c2867f775da856afb34233643acb3eec85395 -
release/0.1.0 b8b279d68a98de31d94140cb889cc516ddbdffca -
release/0.1.1 82939eba97c7e141cdde1d9584da3204efe31866 -
release/0.1.2 5f8031af0431bcff581173a8de6e8dba5b4de84c -
release/2.0.0 cb883cf49e13cecc0ce1a3d39f33384898528fe3 -
release/2.0.1 a5c299fa89f43439a452e76dbbd6f493ac077af0 -
release/2.0.2 5ab5249634b4a804488c148a248b0c1397420a8a -
release/2.0.3 27745e0347e901eebd2c70d405157d25432ced6a -
release/2.0.4 88f2f179791b1486c70973a1ed737d877adfd09f -
release/2.1.0 7f87e2da6232b1106f217f71a6dfe19892e5c4b5 -
AUDIT
if [[ "$mode" == "--dry-run" ]]; then
  echo "Dry run: no remote branches or local branches removed."
  exit 0
fi
git switch main
git merge --ff-only origin/main
test "$(git rev-parse HEAD)" = "$main" || { echo "Local main differs; stopping." >&2; exit 1; }
test "$(git ls-remote --heads origin refs/heads/main | awk '{print $1}')" = "$main" || { echo "Remote main changed; rerun audit." >&2; exit 1; }
if (( ${#specs[@]} )); then
  git push --atomic "${leases[@]}" origin "${specs[@]}"
fi
git fetch origin --prune
# Local branches: remove only when safely merged and not checked out in another worktree.
# Promotion branches may be unmerged locally; retain unless already identical to archive tag.
while read -r name sha archive; do
  if git show-ref --verify --quiet "refs/heads/$name"; then
    localsha=$(git rev-parse "refs/heads/$name")
    if git merge-base --is-ancestor "$localsha" HEAD; then
      git branch -d "$name" || echo "Retained local branch: $name"
    elif [[ "$archive" != "-" && "$localsha" == "$sha" ]] && [[ "$(git ls-remote --tags origin "refs/tags/$archive" | awk '{print $1}')" == "$sha" ]]; then
      # Exact archived promotion commit; delete via update-ref only if not checked out.
      if git worktree list --porcelain | grep -Fxq "branch refs/heads/$name"; then
        echo "Retained checked-out branch: $name"
      else
        git branch -D "$name"
      fi
    else
      echo "Retained local unmerged branch: $name"
    fi
  fi
done <<'AUDIT'
archive/pre-rc2-legacy ee30753aba8b6178c6df8f9c176f2ec4f31aebf6 -
develop e50243341f5982a1ec053bee6ff049b166241887 -
development-2.0 5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3 -
development-2.1 389ee85a38f9c493890bf9252728b9dc3781c21c -
feature/beta-0.1.0-cleanup f38df9cb14ed7ad5e59d13c1b876333800a9d24a -
feature/beta-0.1.0-favorites 63a1cb9ea9310ad5ac84b82f2e6b70b78bded5b4 -
feature/beta-0.1.0-navigation 005029aa3472d67047aefcdc745750402b15a2c9 -
feature/beta-0.1.0-onboarding 5564e2914957f5b2e1a4b5b656629c005d45d4e7 -
feature/beta-0.1.0-performance 8e34fca054df95f4db88d3f2cae97142339d13c4 -
feature/beta-0.1.0 efc905f7aba808c066935298298efc73e32c2c0f -
feature/jellyfin-foundation a0f3d5009c289ff7e6b6b89bf19598ec5eddefcc -
feature/preview-3.21-ux 736747912f29affac430adcb2668d29f5fd7c0dc -
feature/preview-3.22-navigation 48f5449838d10815e1179c822882327c55fc5c11 -
feature/preview-3.23-performance febd665683ae09b436fd132fdfaef05678ac0047 -
feature/preview-3.23.1-source-filter 06731c8345c8995a4d7e51e8aa7ea6360299aa1d -
feature/preview-3.24-hardening 99ae9208a122d2f2b143b8ace044f6a371ab96ab -
hotfix/2.0.1 0c10348c16b8306a1f1beac869432b374399ef83 -
hotfix/2.0.2 2118722d54cdb4d2989d86eed97c2c1376a26103 -
hotfix/2.0.3 eade3c4349b02420b8d6bce92aea51b33359c906 -
hotfix/2.0.4 834515bd155a1f7026eb6d04db718caa153c5199 -
promote/2.0.4 500b794249249252c9f50b40429999a6ce243933 archive/promote-2.0.4
promote/2.1.0 a713e6738effaab95f81ecb363359c082a74d818 archive/promote-2.1.0
release/0.1.0-rc.1 4dd02061b4769e58c261b14c9791858944333e35 -
release/0.1.0-rc.1.1 32e3cd06b7efcf27a4a867a4084cce7af092a02b -
release/0.1.0-rc.1.2 f63720c30e70df0a800fd026d4bfe759c9bc2b27 -
release/0.1.0-rc.1.3 ee30753aba8b6178c6df8f9c176f2ec4f31aebf6 -
release/0.1.0-rc.2 8c6c2867f775da856afb34233643acb3eec85395 -
release/0.1.0 b8b279d68a98de31d94140cb889cc516ddbdffca -
release/0.1.1 82939eba97c7e141cdde1d9584da3204efe31866 -
release/0.1.2 5f8031af0431bcff581173a8de6e8dba5b4de84c -
release/2.0.0 cb883cf49e13cecc0ce1a3d39f33384898528fe3 -
release/2.0.1 a5c299fa89f43439a452e76dbbd6f493ac077af0 -
release/2.0.2 5ab5249634b4a804488c148a248b0c1397420a8a -
release/2.0.3 27745e0347e901eebd2c70d405157d25432ced6a -
release/2.0.4 88f2f179791b1486c70973a1ed737d877adfd09f -
release/2.1.0 7f87e2da6232b1106f217f71a6dfe19892e5c4b5 -
AUDIT
echo "=== Remaining remote branches ==="
git ls-remote --heads origin
echo "=== Remaining local branches ==="
git branch -vv
echo "Branch cleanup complete. Release tags and installers unchanged."
