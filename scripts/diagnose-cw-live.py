#!/usr/bin/env python3
"""Read-only CW diagnostic, same Jellyfin queries as Beta 10; no local cache writes."""
import argparse
import concurrent.futures
import datetime
import hashlib
import json
import re
import socket
import ssl
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

FIELDS = "ProviderIds,Overview,ChildCount"
MAX_BYTES = 16 * 1024 * 1024

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def account_session():
    p = subprocess.run(["/usr/bin/security", "find-generic-password", "-s",
                        "local.alfred.aiostreams-addon.preview", "-a", "jellyfin-session", "-w"],
                       capture_output=True, check=True, timeout=90)
    a = json.loads(p.stdout)
    token = a["login"]["AccessToken"]
    user = a["login"]["User"]["Id"]
    base = a["server"].rstrip("/")
    device = "".join(c for c in a["deviceID"] if c.isascii() and (c.isalnum() or c == "-"))
    u = urllib.parse.urlsplit(base)
    if u.scheme != "https" or not u.hostname or u.username or u.password or u.query or u.fragment:
        raise ValueError("invalid endpoint")
    if not all(isinstance(v, str) and v and "\r" not in v and "\n" not in v
               for v in (token, user, device)):
        raise ValueError("invalid session")
    headers = {"Accept": "application/json", "X-Emby-Token": token,
               "Authorization": f'MediaBrowser Client="AIOStreams Add-on", Device="Alfred", DeviceId="{device}", Version="0.1.0"'}
    return a, base, user, headers

def error_category(exc):
    if isinstance(exc, urllib.error.HTTPError):
        return f"HTTP-{exc.code}"
    if isinstance(exc, urllib.error.URLError):
        return error_category(exc.reason) if isinstance(exc.reason, BaseException) else "network"
    if isinstance(exc, (socket.timeout, TimeoutError)):
        return "timeout"
    if isinstance(exc, socket.gaierror):
        return f"dns-{exc.errno}"
    if isinstance(exc, ssl.SSLCertVerificationError):
        return "tls-certificate"
    if isinstance(exc, ssl.SSLError):
        return "tls"
    if isinstance(exc, OSError):
        return f"os-error-{exc.errno}" if isinstance(exc.errno, int) else "os-error"
    if isinstance(exc, (ValueError, TypeError, UnicodeError)):
        return "decode-or-invalid"
    return type(exc).__name__

def normalized(value):
    if not isinstance(value, str):
        return ""
    v = value.replace("-", "").lower()
    return v if re.fullmatch(r"[0-9a-f]{32}", v) else ""

def valid_rows(rows):
    result = []
    for row in rows:
        if not isinstance(row, dict) or not normalized(row.get("Id")):
            continue
        name = row.get("Name")
        if isinstance(name, str) and row.get("ProductionYear") is None and "rate limit" in name.lower() and ("⏱" in name or "yastream" in name.lower()):
            continue
        result.append(row)
    return result

def state(row):
    data = row.get("UserData")
    if not isinstance(data, dict):
        return None, None
    played = data.get("Played")
    ticks = data.get("PlaybackPositionTicks")
    return (played if isinstance(played, bool) else None,
            max(0, ticks) // 10000 if isinstance(ticks, int) and not isinstance(ticks, bool) else None)

def stamp(value):
    if not isinstance(value, str):
        return 0
    try:
        if len(value) == 10:
            value += "T00:00:00Z"
        d = datetime.datetime.fromisoformat(value.replace("Z", "+00:00"))
        return d.timestamp() if d.tzinfo else 0
    except (ValueError, OverflowError, OSError):
        return 0

def merged(resume, nextup):
    seen, ranked = set(), []
    now = time.time()
    for row in valid_rows(resume) + valid_rows(nextup):
        keys = {normalized(row.get("Id")), normalized(row.get("SeriesId"))} - {""}
        if keys & seen:
            continue
        seen |= keys
        user = row.get("UserData") or {}
        aio = row.get("aiostreams") or {}
        watched = stamp(aio.get("showWatchedAt") or user.get("LastPlayedDate"))
        rank = max(watched, min(stamp(row.get("PremiereDate")), now)) if watched else 0
        ranked.append((rank, len(ranked), row))
    return [r for _, _, r in sorted(ranked, key=lambda v: (-v[0], v[1]))]

def group_key(row):
    return normalized(row.get("SeriesId")) or normalized(row.get("Id"))

def compare(label, old, new, limited=False):
    a = {group_key(r): r for r in old if group_key(r)}
    b = {group_key(r): r for r in new if group_key(r)}
    common = a.keys() & b.keys()
    changed_ep = changed_pos = changed_played = unknown = 0
    for key in common:
        if normalized(a[key].get("Id")) != normalized(b[key].get("Id")):
            changed_ep += 1
            continue
        x, y = state(a[key]), state(b[key])
        if None in x or None in y:
            unknown += 1
        if x[1] is not None and y[1] is not None and abs(x[1]-y[1]) >= 1000:
            changed_pos += 1
        if x[0] is not None and y[0] is not None and x[0] != y[0]:
            changed_played += 1
    print(f"{label}: shared={len(common)} identity-changed={changed_ep} "
          f"position-changed>=1s={changed_pos} played-changed={changed_played} unknown-state={unknown}")
    print(f"  only-old={len(a.keys()-b.keys())} only-new={len(b.keys()-a.keys())}"
          + (" (limited window; absence is not removal)" if limited else " (bounded shelf membership differences, not proof of deletion)"))

def cached_snapshot(a):
    # Foundation's JSONSerialization may escape slash characters. Accept
    # only a filename derived from the active account's exact key components.
    raw = json.dumps([a["server"], a["deviceID"], a["login"]["User"]["Id"]],
                     ensure_ascii=False, separators=(",", ":"))
    names = {hashlib.sha256(s.encode()).hexdigest() + ".json"
             for s in (raw, raw.replace("/", r"\/"))}
    root = Path(tempfile.gettempdir()) / "local.alfred.aiostreams-addon.preview" / "continue-snapshot-v1"
    files = [root / n for n in names if (root / n).is_file()]
    if len(files) != 1:
        print("Local snapshot: exact account match unavailable; skip comparison.")
        return None
    try:
        p = files[0]
        if p.stat().st_size > 2_000_000 or p.is_symlink():
            raise ValueError()
        d = json.loads(p.read_text())
        rows = d.get("items")
        if not isinstance(rows, list) or len(rows) > 150:
            raise ValueError()
        if not d.get("expanded", True) or d.get("resumeUnavailable") or d.get("nextUnavailable"):
            print("Local snapshot: incomplete; skip comparison.")
            return None
        fetched = d.get("fetchedAt")
        if isinstance(fetched, (int, float)):
            age = max(time.time() - (fetched + 978307200), time.time() - p.stat().st_mtime)
        else:
            age = time.time() - p.stat().st_mtime
        print(f"Local snapshot: {len(rows)} items; age={age:.1f}s")
        return valid_rows(rows)
    except (OSError, ValueError, TypeError):
        print("Local snapshot: unreadable; skip comparison.")
        return None

def request(base, user, headers, side, limit, timeout=30):
    query = {"UserId": user, "EnableUserData": "true", "Fields": FIELDS, "Limit": str(limit)}
    if side == "R":
        path = "/UserItems/Resume"
        query["MediaTypes"] = "Video"
    else:
        path = "/Shows/NextUp"
        query["EnableResumable"] = "false"
    start = time.monotonic()
    try:
        req = urllib.request.Request(base + path + "?" + urllib.parse.urlencode(query), headers=headers)
        opener = urllib.request.build_opener(NoRedirect())
        with opener.open(req, timeout=timeout) as response:
            raw = response.read(MAX_BYTES+1)
            if len(raw) > MAX_BYTES:
                raise ValueError("response too large")
            data = json.loads(raw)
        rows = data["Items"]
        if not isinstance(rows, list) or any(not isinstance(r, dict) for r in rows):
            raise ValueError("invalid page")
        return rows, time.monotonic()-start, "ok"
    except Exception as exc:
        return None, time.monotonic()-start, error_category(exc)

def pair(base, user, headers, short):
    limits = (12, 12) if short else (100, 50)
    start = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        futures = [pool.submit(request, base, user, headers, side, limit)
                   for side, limit in zip(("R", "N"), limits)]
        results = [f.result() for f in futures]
    for side, limit, (rows, elapsed, outcome) in zip(("R", "N"), limits, results):
        print(f"{side}{limit}: {elapsed:.3f}s {outcome} items={len(rows) if rows is not None else '-'}"
              + (f" within-8s={'yes' if outcome == 'ok' and elapsed <= 8 else 'no'}" if short else ""))
    print(f"Pair wall time: {time.monotonic()-start:.3f}s")
    if any(rows is None for rows, _, _ in results):
        return None
    rows = merged(results[0][0], results[1][0])
    print("Merged unique rows:", len(rows))
    return rows

def self_test():
    series = "1"*32
    a = {"Id": "2"*32, "SeriesId": series, "UserData": {"Played": False, "PlaybackPositionTicks": 10000000}}
    b = {"Id": "3"*32, "SeriesId": series, "UserData": {"Played": False, "PlaybackPositionTicks": 0}}
    assert merged([a], [b]) == [a]
    assert merged([], [b]) == [b]
    assert state(a) == (False, 1000)
    assert state({}) == (None, None)
    assert error_category(urllib.error.URLError(socket.gaierror(-2, "redacted"))) == "dns--2"
    assert error_category(urllib.error.URLError(socket.timeout())) == "timeout"
    assert normalized("not-id") == ""
    print("Synthetic diagnostic self-test: PASS (7 assertions)")
    return 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rounds", type=int, choices=(1, 2), default=2)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    # Do not overlap the Alfred refresh worker with this benchmark.
    p = subprocess.run(["pgrep", "-x", "aio-preview"], capture_output=True)
    if p.returncode != 1:
        print("STOP: native Alfred handler/worker active or process check unavailable. Close Alfred and run after the current job finishes.")
        return 2
    try:
        account, base, user, headers = account_session()
    except Exception as exc:
        print("Cannot read existing Alfred session:", error_category(exc))
        print("No credentials printed. Check Keychain access and configured session.")
        return 1
    print("=== CW API BENCHMARK ===")
    print(datetime.datetime.now().astimezone().isoformat(timespec="seconds"))
    print("Same authenticated GET queries as Alfred; Python transport, 30s socket timeout, no retry.")
    print("No forced cold cache. Server reads may warm caches or trigger its normal tracker pull.")
    old = cached_snapshot(account)
    last_full = None
    for i in range(args.rounds):
        order = (True, False) if i == 0 else (False, True)
        results = {}
        for short in order:
            print(f"\nRound {i+1}: {'12/12' if short else '100/50'}")
            results[short] = pair(base, user, headers, short)
            time.sleep(1)
        small, full = results.get(True), results.get(False)
        if small is not None and full is not None:
            top_small, top_full = small[:12], full[:12]
            compare("Limited vs full top 12", top_small, top_full, limited=True)
            print("Exact top-12 order equal:", [normalized(r["Id"]) for r in top_small] ==
                  [normalized(r["Id"]) for r in top_full])
        if full is not None:
            if old is not None:
                compare("Cached shelf vs live full", old, full)
            if last_full is not None:
                compare("Previous full vs current full", last_full, full)
            last_full = full
    print("\nDone. No local cache, settings, session or watch-state writes performed.")
    print("This is an observational benchmark, not proof of atomic tracker synchronization.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
