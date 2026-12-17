#!/usr/bin/env bash
# Audited branch retirement for Stable 2.1.2; no release tags or assets modified.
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
git merge-base --is-ancestor 530f28abda1550af9d3dbab98ff95e75e1e40a66 origin/main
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
development-2.1.1 0c8bc815c59887719fbb23b48287543fd42e25ed -
development-2.1.2 9da8b973e489a2b2ae216e28a11256e3e8ae1052 -
promote/2.1.1 d22e0f55cc8d310c627516c78b05ffe21116c95d archive/promote-2.1.1
promote/2.1.2 1252f9e230358ed94c871abdb80d597fc24d4187 archive/promote-2.1.2
release/2.1.1 052c9671868e0938719cc21f8643dd58470dfc4e -
release/2.1.2 530f28abda1550af9d3dbab98ff95e75e1e40a66 -
AUDIT
if [[ "$mode" == "--dry-run" ]]; then
  echo "Dry run: no remote branches or local branches removed."
  exit 0
fi
git switch main
git merge --ff-only origin/main
test "$(git rev-parse HEAD)" = "$main" || { echo "Local main differs; stopping." >&2; exit 1; }
test "$(git ls-remote --heads origin refs/heads/main | awk '{print $1}')" = "$main" || { echo "Remote main changed; rerun audit." >&2; exit 1; }
if [[ ${specs[0]+present} ]]; then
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
development-2.1.1 0c8bc815c59887719fbb23b48287543fd42e25ed -
development-2.1.2 9da8b973e489a2b2ae216e28a11256e3e8ae1052 -
promote/2.1.1 d22e0f55cc8d310c627516c78b05ffe21116c95d archive/promote-2.1.1
promote/2.1.2 1252f9e230358ed94c871abdb80d597fc24d4187 archive/promote-2.1.2
release/2.1.1 052c9671868e0938719cc21f8643dd58470dfc4e -
release/2.1.2 530f28abda1550af9d3dbab98ff95e75e1e40a66 -
AUDIT
echo "=== Remaining remote branches ==="
git ls-remote --heads origin
echo "=== Remaining local branches ==="
git branch -vv
echo "Branch cleanup complete. Release tags and installers unchanged."
