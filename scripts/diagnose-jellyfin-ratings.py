#!/usr/bin/env python3
"""Read-only macOS Jellyfin wire rating comparison. Never prints session credentials."""
import datetime
import getpass
import json
import math
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request

SERIES = "a1210200000093b2b6ffffffff000000"
SEASON = "a1310200000093b2b60004ffff000000"
BASELINE = set(range(1, 38)) - {13, 27, 29}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


OPENER = urllib.request.build_opener(NoRedirect())


def get_json(label, url, headers=None):
    start = time.monotonic()
    try:
        req = urllib.request.Request(url, headers=headers or {"Accept": "application/json"})
        with OPENER.open(req, timeout=45) as response:
            data = json.load(response)
        print(label, datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
              f"{(time.monotonic()-start)*1000:.0f}ms")
        return data
    except urllib.error.HTTPError as exc:
        print(label, "HTTP", exc.code, "(redirects intentionally disabled)")
    except Exception as exc:
        print(label, "failed:", type(exc).__name__)
    return None


def valid(value):
    try:
        n = float(value)
        return not isinstance(value, bool) and math.isfinite(n) and 0 < n <= 10
    except (TypeError, ValueError, OverflowError):
        return False


def summarize(label, data, raw=False):
    if not isinstance(data, dict):
        return None
    if raw:
        rows = [v for v in (data.get("meta") or {}).get("videos", []) if str(v.get("season")) == "4"]
    else:
        rows = data.get("Items", [])
    scores = {}
    for row in rows:
        try:
            ep = int(row.get("episode" if raw else "IndexNumber"))
        except (TypeError, ValueError):
            continue
        scores[ep] = row.get("rating" if raw else "CommunityRating")
    good = {ep for ep, score in scores.items() if valid(score)}
    print(f"{label}: rows={len(rows)} unique={len(scores)} valid={len(good)}")
    print("Missing baseline ratings:", sorted(BASELINE - good))
    print("Missing episode numbers:", sorted(set(range(1, 38)) - set(scores)))
    print("Ratings:", " ".join(f"E{ep:02d}={score if valid(score) else repr(score)}"
                               for ep, score in sorted(scores.items())
                               if score is None or isinstance(score, (int, float)) or valid(score)))
    return scores


def main():
    try:
        result = subprocess.run(
            ["/usr/bin/security", "find-generic-password", "-s",
             "local.alfred.aiostreams-addon.preview", "-a", "jellyfin-session", "-w"],
            capture_output=True, check=True, timeout=90)
        account = json.loads(result.stdout)
        login = account["login"]
        token = login["AccessToken"]
        user_id = login["User"]["Id"]
        base = account["server"].rstrip("/")
        device = "".join(c for c in account["deviceID"] if c.isascii() and (c.isalnum() or c == "-"))
        u = urllib.parse.urlsplit(base)
        if u.scheme not in ("http", "https") or not u.hostname or u.username or u.password or u.query or u.fragment:
            raise ValueError("invalid server")
        if not token or not user_id or not device:
            raise ValueError("incomplete session")
    except Exception as exc:
        print("Cannot read Alfred session:", type(exc).__name__)
        print("No credentials printed. Check Keychain access or existing Alfred connection.")
        return 1

    # Same configured server, user, token, device ID and MediaBrowser header as Alfred.
    # Python's transport User-Agent differs from URLSession.
    auth = {"Accept": "application/json", "X-Emby-Token": token,
            "Authorization": f'MediaBrowser Client="AIOStreams Add-on", Device="Alfred", DeviceId="{device}", Version="0.1.0"'}
    info = get_json("Public server info", base + "/System/Info/Public")
    if isinstance(info, dict):
        version = (info.get("aiostreams") or {}).get("version") or {}
        if isinstance(version, dict):
            for key in ("tag", "channel", "commit"):
                value = version.get(key)
                if isinstance(value, str) and len(value) <= 128 and all(c.isalnum() or c in ".-_+" for c in value):
                    print(key + ":", value)
        else:
            print("No structured AIOStreams version")

    manifest = getpass.getpass("Same-config AIOStreams manifest URL (optional, Enter to skip): ").strip()
    meta_url = None
    if manifest:
        if manifest.startswith("stremio://"):
            manifest = "https://" + manifest[len("stremio://"):]
        m = urllib.parse.urlsplit(manifest)
        if m.scheme in ("http", "https") and m.hostname and not m.username and not m.password and m.path.endswith("/manifest.json"):
            meta_url = urllib.parse.urlunsplit((m.scheme, m.netloc, m.path[:-len("/manifest.json")] +
                                               "/meta/series/tt9679542.json", m.query, ""))
        else:
            print("Invalid manifest format; skipping Stremio comparison")

    endpoint = base + "/Shows/" + SERIES + "/Episodes"
    query = {"UserId": user_id, "EnableUserData": "true", "Fields": "ProviderIds,Overview,ChildCount",
             "StartIndex": "0", "Limit": "100", "SeasonId": SEASON}

    def jelly(label, params):
        return summarize(label, get_json(label, endpoint + "?" + urllib.parse.urlencode(params), auth))

    first = jelly("L3 exact Alfred query", query)
    meta = summarize("L2 Stremio", get_json("L2 Stremio", meta_url), raw=True) if meta_url else None
    second = jelly("L3 exact repeat", query)
    alternate = dict(query)
    del alternate["SeasonId"]
    alternate["Season"] = "4"
    jelly("L3 numeric season", alternate)
    if meta is not None and second is not None:
        print("L2 valid but L3 missing:", sorted(ep for ep, score in meta.items()
                                                if valid(score) and not valid(second.get(ep))))
    if first is not None and second is not None:
        print("Exact query changed scores:", sorted(ep for ep in first.keys() | second.keys()
                                                  if first.get(ep) != second.get(ep)))
    print("Done. No session, configuration, watch state or cache was deleted.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
