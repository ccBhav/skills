#!/usr/bin/env bash
# List config key names used at <head> that are new since <base>.
# Usage: scan-config-keys.sh <base-ref> <head-ref>     (run inside the repo)
# Output (tab-separated): kind  key  first file that uses it
#   KEY    read from the environment (JS/TS, Python, Go)
#   MAYBE  a quoted UPPER_SNAKE name that looks like config; read the code to decide
# Reads committed source only. Tests, docs, lockfiles and dotenv files are skipped.
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 <base-ref> <head-ref>" >&2; exit 2; }
base=$(git rev-parse --verify --quiet "$1^{commit}") || { echo "unknown ref: $1" >&2; exit 2; }
head=$(git rev-parse --verify --quiet "$2^{commit}") || { echo "unknown ref: $2" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)"

skip=(':(exclude,glob)**/*.md' ':(exclude,glob)**/*lock*' ':(exclude,glob)**/.env*'
      ':(exclude,glob)test/**' ':(exclude,glob)tests/**' ':(exclude,glob)**/__tests__/**'
      ':(exclude,glob)**/*.test.*' ':(exclude,glob)**/*.spec.*' ':(exclude,glob)**/*_test.go'
      ':(exclude,glob)**/dist/**' ':(exclude,glob)**/node_modules/**')

env_re="(process\.env|import\.meta\.env)(\.[A-Z][A-Z0-9_]+|\[['\"][A-Z][A-Z0-9_]+['\"]\])"
env_re="$env_re|os\.(environ(\.get)?|getenv|Getenv|LookupEnv)[[(]['\"][A-Z][A-Z0-9_]+['\"]"
maybe_re="['\"][A-Z][A-Z0-9]*(_[A-Z0-9]+)*_(URL|URI|KEY|SECRET|TOKEN|ARN|BUCKET|HOST|PASSWORD|DSN|ENDPOINT|REGION|SID|CLIENT_ID|API_ID|PRICE_ID|QUEUE)['\"]"

# git grep exits 1 for "no match", which is fine; anything higher is a real error.
search() { git grep -I -o -E "$2" "$1" -- . "${skip[@]}" || [ $? -eq 1 ]; }
# "<sha>:<path>:<match>" -> "<KEY>\t<path>"
keys() { awk -F: '{ k=$NF; sub(/^.*env\./, "", k); sub(/^.*[[(]/, "", k); gsub(/[^A-Z0-9_]/, "", k); if (k != "") print k "\t" $2 }' | sort -u -t$'\t' -k1,1; }
# Lines of $2 whose key is not in $1. (FILENAME test: $1 may be empty.)
fresh() { awk -F'\t' -v known="$1" 'FILENAME==known { old[$1]=1; next } !($1 in old)' "$1" "$2"; }

tmp=$(mktemp -d); trap 'rm -r "$tmp"' EXIT
search "$base" "$env_re"   | keys > "$tmp/env.base"
search "$head" "$env_re"   | keys > "$tmp/env.head"
search "$base" "$maybe_re" | keys > "$tmp/maybe.base"
search "$head" "$maybe_re" | keys > "$tmp/maybe.head"

fresh "$tmp/env.base" "$tmp/env.head" > "$tmp/env.new"
# A quoted name already listed as KEY, or already in use at base, adds nothing.
cat "$tmp/maybe.base" "$tmp/env.base" "$tmp/env.new" > "$tmp/known"
awk '{ print "KEY\t" $0 }' "$tmp/env.new"
fresh "$tmp/known" "$tmp/maybe.head" | awk '{ print "MAYBE\t" $0 }'
