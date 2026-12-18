#!/usr/bin/env python3
"""Prepare one simulated expired complete CW snapshot; never touch server caches."""
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

def main():
    if subprocess.run(["pgrep", "-x", "aio-preview"], capture_output=True).returncode != 1:
        raise SystemExit("STOP: close Alfred Add-on and ensure no handler is running.")
    root = Path(tempfile.gettempdir()) / "local.alfred.aiostreams-addon.preview"
    files = list((root / "continue-snapshot-v1").glob("*.json"))
    if len(files) != 1:
        raise SystemExit("STOP: need exactly one current account snapshot.")
    path = files[0]
    stat = path.stat()
    if stat.st_size > 2_000_000 or path.is_symlink():
        raise SystemExit("STOP: invalid snapshot file.")
    data = json.loads(path.read_text())
    items = data.get("items")
    if (not isinstance(items, list) or len(items) > 150 or not items
        or data.get("expanded", True) is not True
        or data.get("resumeUnavailable") is not False
        or data.get("nextUnavailable") is not False or data.get("lastError")):
        raise SystemExit("STOP: need a healthy complete nonempty snapshot.")
    epoch = 978307200  # Foundation Date JSON epoch: 2001-01-01 UTC
    now = time.time()
    fetched = data.get("fetchedAt")
    if fetched is None:
        fetched = stat.st_mtime - epoch
    if not isinstance(fetched, (int, float)) or not math.isfinite(fetched):
        raise SystemExit("STOP: unexpected snapshot timestamp.")
    age = max(now - (fetched + epoch), now - stat.st_mtime)
    if not (0 <= now - (fetched + epoch) <= 86400 and 0 <= now - stat.st_mtime <= 86400):
        raise SystemExit("STOP: snapshot timestamp invalid or beyond 24h.")
    last = data.get("lastAttempt")
    if last is not None and (not isinstance(last, (int, float)) or not math.isfinite(last)):
        raise SystemExit("STOP: invalid attempt timestamp.")
    if last is not None and 0 <= now - (last + epoch) < 30:
        raise SystemExit("STOP: previous fetch ended less than 30s ago; retry after cooldown.")
    if age > 900:
        print(f"Already stale ({age/60:.1f}m); no file changed.")
    else:
        backup = path.with_name(path.name + ".swr-qa-backup-" + str(time.time_ns()))
        with backup.open("xb") as out:
            os.chmod(backup, 0o600)
            with path.open("rb") as src:
                shutil.copyfileobj(src, out)
        data["fetchedAt"] = min(fetched, now - epoch - 16*60)
        fd, tmp = tempfile.mkstemp(dir=path.parent)
        try:
            with os.fdopen(fd, "w") as out:
                json.dump(data, out, separators=(",", ":"))
            if (path.stat().st_mtime_ns != stat.st_mtime_ns
                or subprocess.run(["pgrep", "-x", "aio-preview"], capture_output=True).returncode != 1):
                raise SystemExit("STOP: concurrent change detected; backup retained.")
            os.replace(tmp, path)
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
        print("Snapshot backed up; fetchedAt simulated as 16 minutes old.")
    print("Items preserved:", len(items))
    print("Open Alfred once using aiop; keep the window open.")
    print("Look for Cached · ... old · Refreshing watch state…")
    print("Then read launch-qa.log after refresh. No server cache changed.")

if __name__ == "__main__":
    main()
