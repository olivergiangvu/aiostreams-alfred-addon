#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
swiftc "$HERE/JellyfinClient.swift" "$HERE/Probe.swift" -o "$TMP/probe"
read -r -p 'Jellyfin server URL (same as Desktop; HTTPS preferred): ' SERVER
if [[ "$SERVER" == http://* ]]; then
  echo 'WARNING: HTTP transmits credentials without TLS. Use only on a trusted local network.' >&2
  read -r -p 'Continue over HTTP? [y/N] ' ACK
  [[ "$ACK" == y || "$ACK" == Y ]] || exit 1
fi
read -r -p 'Username/profile: ' USERNAME
TERM="" SERIES="" ITEM=""
if [[ "${1:-}" != --home ]]; then
  read -r -p 'Search term [Fired Up]: ' TERM
  read -r -p 'Series ID for episode listing (optional): ' SERIES
  read -r -p 'Movie/episode ID for source listing (optional; overrides series): ' ITEM
fi
read -r -s -p 'Password: ' PW; echo
if [[ "${1:-}" == --home ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "home" --home
elif [[ -n "$ITEM" ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}" --sources "$ITEM"
elif [[ -n "$SERIES" ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}" "$SERIES"
else
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}"
fi
unset PW
