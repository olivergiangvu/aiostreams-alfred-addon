#!/usr/bin/env python3
"""Read-only Dr. Stone S4 diagnostic. Prints episode numbers, scores, eligibility only."""
import argparse
import datetime as dt
import json
import math
import os
from pathlib import Path
import tempfile
import time
import urllib.request

SERIES = "a1210200000093b2b6ffffffff000000"
SEASON = "a1310200000093b2b60004ffff000000"
BASELINE = set(range(1, 38)) - {13, 27, 29}
RAW = "http://127.0.0.1:18123/meta/series/tt9679542.json"


def valid(value):
    if isinstance(value, bool):
        return False
    try:
        x = float(value)
        return math.isfinite(x) and 0 < x <= 10
    except (ValueError, TypeError, OverflowError):
        return False


def number(value):
    try:
        return int(value)
    except (ValueError, TypeError, OverflowError):
        return 0


def unaired(item):
    if str(item.get("LocationType", "")).lower() == "virtual":
        return True
    try:
        date = dt.datetime.fromisoformat(str(item.get("PremiereDate", "")).replace("Z", "+00:00"))
        if date.tzinfo is None:
            date = date.replace(tzinfo=dt.timezone.utc)
        return date > dt.datetime.now(dt.timezone.utc)
    except ValueError:
        return False


def report(label, rows, raw=False):
    print("\n==", label, "==")
    seen, valid_numbers, eligible_numbers = set(), set(), set()
    for item in sorted(rows, key=lambda x: number(x.get("episode" if raw else "IndexNumber"))):
        ep = number(item.get("episode" if raw else "IndexNumber"))
        seen.add(ep)
        value = item.get("rating" if raw else "CommunityRating")
        good = valid(value)
        if good:
            valid_numbers.add(ep)
        if raw:
            source = item.get("ratingSource")
            source = source if source in ("imdb", "tmdb", "trakt", "tvdb", "mal") else "unknown"
            status = "valid/" + source if good else "missing-or-invalid"
        elif not good:
            status = "missing-or-invalid"
        elif item.get("Type") != "Episode":
            status = "not-episode"
        elif unaired(item):
            status = "unaired"
        elif (item.get("aiostreams") or {}).get("ratings"):
            status = "explicit-multi-source"
        else:
            status = "IMDb-eligible"
            eligible_numbers.add(ep)
        safe = str(float(value)) if good else ("null" if value is None else "invalid")
        print(f"E{ep:02d}  {safe:>7}  {status}")
    print(f"Rows={len(rows)} Unique episodes={len(seen)} Valid ratings={len(valid_numbers)}")
    if not raw:
        print(f"Eligible badges={len(eligible_numbers)} (assuming enabled preference and packaged asset)")
    print("Previously rated, now missing:", sorted(BASELINE - valid_numbers))
    print("Baseline unrated, now valid:", sorted(valid_numbers - BASELINE))
    print("Missing episode numbers:", sorted(set(range(1, 38)) - seen))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--trace", action="store_true", help="read recent in-process episode rating observations")
    modes.add_argument("--raw", action="store_true", help="fetch raw aggregator on home server")
    modes.add_argument("--jellyfin-json", type=Path, help="read a locally saved exact Jellyfin response")
    args = parser.parse_args()
    if args.trace:
        events = []
        root = Path(tempfile.gettempdir()) / "local.alfred.aiostreams-addon.preview" / "rating-observations-v1"
        for path in root.glob("*.json"):
            try:
                if path.stat().st_size > 4 * 1024 * 1024:
                    continue
                events.extend(e for e in json.loads(path.read_text())
                              if e.get("series") == SERIES and e.get("season") == SEASON)
            except (OSError, ValueError, TypeError, AttributeError):
                continue
        if not events:
            print("No rating observations. Install beta.2, enable Show timing and Episode IMDb logo, then open Dr. Stone S4.")
            return 2
        for event in sorted(events, key=lambda x: x["at"])[-12:]:
            stamp = dt.datetime.fromtimestamp(event["at"]).isoformat(timespec="seconds")
            print(f"\n{stamp} | {event['version']} | {','.join(event['origins'])} | API {event['apiMs']}ms | rows={event['rows']} valid={event['valid']} badges={event['badges']} logo={event['logoAvailable']}")
            samples = event["samples"]
            good = {e["episode"] for e in samples if e["valid"]}
            print("Previously rated, now missing:", sorted(BASELINE - good))
            print("Valid but no badge:", sorted(e["episode"] for e in samples if e["valid"] and not e["badge"]))
            print("Cached badges:", event.get("cachedBadges", 0),
                  "Episodes:", sorted(e["episode"] for e in samples if e.get("cached")))
            for e in samples:
                if e["episode"] in BASELINE and (not e["valid"] or not e["badge"]):
                    print(f"  E{e['episode']:02d} score={e['score']} valid={e['valid']} unaired={e['unaired']} explicit={e['explicitRatings']} badge={e['badge']}")
        return 0
    if args.raw:
        started = time.monotonic()
        try:
            with urllib.request.urlopen(RAW, timeout=120) as response:
                data = json.load(response)
            rows = [v for v in (data.get("meta") or {}).get("videos", []) if str(v.get("season")) == "4"]
        except Exception as error:
            print("Raw fetch failed:", type(error).__name__)
            return 1
        print(f"Raw request seconds={time.monotonic() - started:.3f}")
        report("Aggregator raw", rows, raw=True)
        return 0
    if args.jellyfin_json:
        data = json.loads(args.jellyfin_json.read_text())
        report("Saved Jellyfin response", data.get("Items", []))
        return 0
    roots = {Path(tempfile.gettempdir())}
    if os.environ.get("TMPDIR"):
        roots.add(Path(os.environ["TMPDIR"]))
    paths = set()
    for temp in roots:
        root = temp / "local.alfred.aiostreams-addon.preview" / "detail-cache-v7"
        paths.update(root.glob(f"*/episodes-{SERIES}-{SEASON}-*.json"))
        paths.update(root.glob(f"*/verified-season-{SEASON}.json"))
    if not paths:
        print("No matching cached page. Capture while the affected screen is open; cache may not be persisted.")
        return 2
    for path in sorted(paths, key=lambda p: p.stat().st_mtime, reverse=True)[:6]:
        age = max(0, time.time() - path.stat().st_mtime)
        data = json.loads(path.read_text())
        print(f"Cache age={age:.1f}s; current 30s TTL {'valid' if age <= 30 else 'expired'}; server total={data.get('TotalRecordCount')}")
        kind = "Verified season snapshot" if path.name.startswith("verified-") else "Episode API page (decoded cache)"
        report(kind, data.get("Items", []))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
