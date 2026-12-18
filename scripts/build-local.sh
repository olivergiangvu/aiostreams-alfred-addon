#!/bin/bash
# Local native QA; do not publish the generated package.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
case "${1:-}" in
  "") OPEN=1 ;;
  --no-open) OPEN=0 ;;
  *) echo "Usage: bash scripts/build-local.sh [--no-open]" >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then exit 2; fi
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS." >&2; exit 1; }
xcrun --find swiftc >/dev/null || { echo "Install Xcode Command Line Tools: xcode-select --install" >&2; exit 1; }
command -v python3 >/dev/null
# Require an exact committed source, not a working tree with unrecorded edits.
if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  echo "Tracked source has local changes; commit or use a clean checkout." >&2
  exit 1
fi
SHA="$(git rev-parse HEAD)"
VERSION="$(python3 -c 'from preview.build import VERSION; print(VERSION)')"
ARCH="$(python3 -c 'import os; print(os.uname().machine)')"
if [[ "$ARCH" != arm64 && "$ARCH" != x86_64 ]]; then exit 1; fi
OUT="$HOME/Downloads/AIOStreams-Local-Builds/$VERSION-${SHA:0:8}-$ARCH"
echo "Local QA: $VERSION · $SHA · $ARCH"
python3 build.py --local-native
SOURCE="$ROOT/.build/aio-local/AIOStreams-Addon-Preview-local.alfredworkflow"
[[ -s "$SOURCE" ]]
mkdir -p "$OUT"
NAME="AIOStreams-Addon-$VERSION-LOCAL-$ARCH.alfredworkflow"
cp "$SOURCE" "$OUT/$NAME"
(
  cd "$OUT"
  shasum -a 256 "$NAME" > SHA256SUMS.txt
  shasum -a 256 -c SHA256SUMS.txt
  printf 'Source commit: %s\nVersion: %s\nBuild mode: LOCAL QA (%s)\n' "$SHA" "$VERSION" "$ARCH" > BUILD-INFO.txt
)
echo "Installer: $OUT/$NAME"
if [[ "$OPEN" == 1 ]]; then
  open "$OUT/$NAME"
fi
