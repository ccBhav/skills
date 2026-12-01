#!/usr/bin/env bash
# List every PR on <head> that is not on <base>, one row per PR, grouped by ticket.
# Usage: list-release.sh [base=origin/main] [head=origin/stage]
# Output (tab-separated): ticket  pr  merge_sha  kind  title
#   kind: merge (revert with `git revert -m 1`), squash (plain `git revert`), direct (no PR)
set -euo pipefail
base=${1:-origin/main}
head=${2:-origin/stage}
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner)

git log --first-parent --reverse --format='%H%x09%P%x09%s' "$base..$head" |
while IFS=$'\t' read -r sha parents subject; do
  pr=$(grep -oE '#[0-9]+' <<<"$subject" | head -1 | tr -d '#' || true)
  if [[ -z $pr ]]; then
    printf '%s\t%s\t%s\t%s\t%s\n' "-" "-" "${sha:0:9}" direct "$subject"
    continue
  fi
  title=$(gh pr view "$pr" -R "$repo" --json title -q .title)
  branch=$(gh pr view "$pr" -R "$repo" --json headRefName -q .headRefName)
  ticket=$( { grep -oiE 'CCA-[0-9]+' <<<"$title $branch" || true; } | head -1 | tr '[:lower:]' '[:upper:]')
  [[ $parents == *" "* ]] && kind=merge || kind=squash
  printf '%s\t%s\t%s\t%s\t%s\n' "${ticket:--}" "$pr" "${sha:0:9}" "$kind" "$title"
done | sort -t$'\t' -k1,1 -s
