#!/usr/bin/env bash
# List every feature PR on <head> that is not on <base>, one row per PR, sorted by ticket.
# cc-devops promotes with merge PRs (dev -> staging -> master), so this walks every merge in the
# range, not just first-parent, and drops the promotion PRs themselves (head dev or staging).
# Usage: list-release.sh [base=origin/master] [head=origin/staging]
# Output (tab-separated): ticket  pr  author  merged_into  title
set -euo pipefail
base=${1:-origin/master}
head=${2:-origin/staging}
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner)

git log --merges --reverse --format='%s' "$base..$head" |
  { grep -oE 'Merge pull request #[0-9]+' || true; } | grep -oE '[0-9]+$' | awk '!seen[$0]++' |
while read -r pr; do
  IFS=$'\t' read -r title branch author into < <(gh pr view "$pr" -R "$repo" \
    --json title,headRefName,author,baseRefName -q '[.title,.headRefName,.author.login,.baseRefName]|@tsv')
  [[ $branch == dev || $branch == staging ]] && continue
  ticket=$( { grep -oiE 'CCA-[0-9]+' <<<"$title $branch" || true; } | head -1 | tr '[:lower:]' '[:upper:]')
  printf '%s\t%s\t%s\t%s\t%s\n' "${ticket:--}" "$pr" "$author" "$into" "$title"
done | sort -t$'\t' -k1,1 -s

# Commits pushed straight onto staging or dev with no PR (they ship too).
git log --no-merges --first-parent --format='%h%x09%s' "$base..$head" |
  while IFS=$'\t' read -r sha subject; do printf '%s\t%s\t%s\t%s\t%s\n' "-" "-" "-" direct "$sha $subject"; done
