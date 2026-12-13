#!/bin/bash
# Run with bash from the local macOS checkout. Interactive window capture only.
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Capture on the Mac with the installed Alfred workflow." >&2
  exit 1
fi
case "${1:-}" in
  search|searching|sources|details|favorites|pinned|shortcuts|settings|continue-watching) view="$1" ;;
  *) echo "Usage: bash scripts/capture-screenshot.sh {search|searching|sources|details|favorites|pinned|shortcuts|settings|continue-watching}" >&2; exit 2 ;;
esac
root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(sed -n 's/^VERSION = "\(.*\)"$/\1/p' "$root/preview/build.py")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z0-9.]+)?$ ]] || { echo "Invalid build version" >&2; exit 1; }
destination="$root/docs/screenshots/$version-$view.png"
if [[ -e "$destination" ]]; then
  echo "File exists: $destination. Move or remove it explicitly before recapturing." >&2
  exit 1
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
echo "Open the installed workflow and prepare the screen. Capture begins in 5 seconds. Esc cancels."
sleep 5
/usr/sbin/screencapture -i -w -o -x "$tmp/capture.png"
if [[ ! -s "$tmp/capture.png" ]]; then
  echo "No screenshot captured." >&2
  exit 1
fi
mkdir -p "$(dirname "$destination")"
mv "$tmp/capture.png" "$destination"
echo "Saved: $destination"
echo "Review the PNG before git add/commit. No upload performed."
