#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$ROOT/.build/aio-preview/aio-preview"
if [[ ! -x "$BINARY" ]]; then
  echo "Build first: python3 preview/build.py" >&2
  exit 1
fi
read -r -p 'Jellyfin HTTPS server URL: ' SERVER
read -r -p 'Username/profile: ' USERNAME
read -r -s -p 'Password: ' PW; echo
printf '%s\n' "$PW" | "$BINARY" configure "$SERVER" "$USERNAME"
unset PW
