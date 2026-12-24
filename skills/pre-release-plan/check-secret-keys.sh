#!/usr/bin/env bash
# Check that keys exist, with a value, in a JSON secret in AWS Secrets Manager.
# Values are resolved by asm-exec (aws-core plugin) inside a child process and never printed.
# Usage: check-secret-keys.sh <secret-id> KEY [KEY...]
#   AWS_PROFILE and AWS_REGION are honoured; the region defaults to ca-central-1.
#   ASM_EXEC may point at the asm-exec script; otherwise PATH and the plugin cache are searched.
# Exit: 0 every key OK, 1 a key is missing or empty, 2 something could not be read.
set -euo pipefail
[ $# -ge 2 ] || { echo "usage: $0 <secret-id> KEY [KEY...]" >&2; exit 2; }
secret=$1; shift
export AWS_REGION=${AWS_REGION:-ca-central-1}

asm=${ASM_EXEC:-$(command -v asm-exec || true)}
if [ -z "$asm" ]; then
  asm=$(ls -t "$HOME"/.claude/plugins/cache/*/aws-core/*/skills/aws-secrets-manager/references/asm-exec 2>/dev/null | head -1 || true)
fi
[ -f "$asm" ] || { echo "asm-exec not found: install the aws-core plugin or set ASM_EXEC" >&2; exit 2; }

echo "secret: $secret ($AWS_REGION)"
status=0
for key in "$@"; do
  [[ $key =~ ^[A-Za-z0-9_.-]+$ ]] || { echo "bad key name: $key" >&2; exit 2; }
  rc=0
  # The child exits 10 for a blank value. Its own output is discarded.
  err=$(CHECK_VALUE="{{resolve:secretsmanager:$secret:SecretString:$key}}" \
    python3 "$asm" -- sh -c 'case "$CHECK_VALUE" in *[![:space:]]*) exit 0 ;; *) exit 10 ;; esac' 2>&1 >/dev/null) || rc=$?
  if [ "$rc" -eq 0 ]; then result=OK
  elif [ "$rc" -eq 10 ]; then result=EMPTY; [ "$status" -eq 2 ] || status=1
  elif [[ $err == *"JSON key '$key' not found"* ]]; then result=MISSING; [ "$status" -eq 2 ] || status=1
  else result=UNREADABLE; status=2
  fi
  printf '%s\t%s\n' "$result" "$key"
done
if [ "$status" -eq 2 ]; then
  echo "UNREADABLE: check the profile, the region, the secret name and secretsmanager read access" >&2
fi
exit "$status"
