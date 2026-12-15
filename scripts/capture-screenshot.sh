#!/bin/bash
# Capture on the main display after a delay, or import a reviewed CleanShot image.
set -euo pipefail
usage() {
  echo "Usage: bash scripts/capture-screenshot.sh VIEW [--import IMAGE | --window]"
  echo "Views: search searching sources details movie-details series-details episode-list similar filmography profile info catalogs favorites pinned shortcuts settings continue-watching"
}
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS." >&2; exit 1; }
case "${1:-}" in
  search|searching|sources|details|movie-details|series-details|episode-list|similar|filmography|profile|info|catalogs|favorites|pinned|shortcuts|settings|continue-watching) view="$1" ;;
  *) usage; exit 2 ;;
esac
root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(sed -n 's/^VERSION = "\(.*\)"$/\1/p' "$root/preview/build.py")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z0-9.]+)?$ ]] || { echo "Invalid source version." >&2; exit 1; }
destination="$root/docs/screenshots/$version-$view.png"
[[ ! -e "$destination" ]] || { echo "File exists: $destination. Rename it before recapturing." >&2; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if [[ $# -eq 3 && "$2" == "--import" ]]; then
  [[ -f "$3" ]] || { echo "Image not found: $3" >&2; exit 1; }
  # sips converts supported formats such as PNG, JPEG and WebP to PNG.
  /usr/bin/sips -s format png "$3" --out "$tmp/capture.png" >/dev/null
elif [[ $# -eq 2 && "$2" == "--window" ]]; then
  echo "In 5 seconds, select the workflow window. Esc cancels."
  sleep 5
  /usr/sbin/screencapture -i -w -o -x "$tmp/capture.png" || { echo "Capture failed or cancelled." >&2; exit 1; }
elif [[ $# -eq 1 ]]; then
  echo "Return to Alfred now. Main display will be captured in 7 seconds (no click required)."
  /usr/sbin/screencapture -x -m -T 7 "$tmp/capture.png" || { echo "Capture failed. Check Screen Recording permission for Terminal." >&2; exit 1; }
else
  usage; exit 2
fi
[[ -s "$tmp/capture.png" ]] || { echo "No screenshot captured. Check Screen Recording permission or use --import." >&2; exit 1; }
/usr/bin/sips -g pixelWidth -g pixelHeight "$tmp/capture.png"
mkdir -p "$(dirname "$destination")"
# Do not overwrite another capture.
(set -o noclobber; cat "$tmp/capture.png" > "$destination")
echo "Saved: $destination"
echo "Review/crop the image and confirm the installed version. No upload or commit performed."
