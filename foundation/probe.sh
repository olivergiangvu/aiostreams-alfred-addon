#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-}"
case "$MODE" in
  "") [[ $# -eq 0 ]] || exit 2 ;;
  --home) [[ $# -eq 1 ]] || exit 2 ;;
  --sources|--episodes)
    if [[ $# -ne 2 || ! "$2" =~ ^[[:xdigit:]]{32}$ ]]; then
      echo "Usage: bash foundation/probe.sh $MODE ITEM_ID (32 hex characters)" >&2
      exit 2
    fi ;;
  *) echo 'Usage: probe.sh [--home | --sources ITEM_ID | --episodes SERIES_ID]' >&2; exit 2 ;;
esac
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
if [[ -z "$MODE" ]]; then
  read -r -p 'Search term [Fired Up]: ' TERM
  read -r -p 'Series ID for episode listing (optional): ' SERIES
  read -r -p 'Movie/episode ID for source listing (optional; overrides series): ' ITEM
fi
read -r -s -p 'Password: ' PW; echo
if [[ "$MODE" == --home ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "home" --home
elif [[ "$MODE" == --sources ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "sources" --sources "$2"
elif [[ "$MODE" == --episodes ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "episodes" "$2"
elif [[ -n "$ITEM" ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}" --sources "$ITEM"
elif [[ -n "$SERIES" ]]; then
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}" "$SERIES"
else
  printf '%s\n' "$PW" | "$TMP/probe" "$SERVER" "$USERNAME" "${TERM:-Fired Up}"
fi
unset PW
