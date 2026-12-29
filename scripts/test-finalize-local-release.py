#!/usr/bin/env python3
"""Offline finalizer regression tests; all git/GitHub calls are mocked."""
import hashlib
import json
import os
import pathlib
import plistlib
import shutil
import struct
import subprocess
import tempfile
import unittest
import zipfile

FINALIZER = pathlib.Path(__file__).resolve().parent / "finalize-local-release.sh"
CANDIDATE = "a" * 40
MAIN_BEFORE = "b" * 40
VERSION = "9.9.9"
TAG = "v" + VERSION
NAMES = [f"AIOStreams-Addon-{VERSION}.alfredworkflow", "BUILD-INFO.txt",
         "RELEASE-NOTES.md", "SHA256SUMS.txt", "THIRD-PARTY-NOTICES.md"]

MOCK_GH = r"""#!/usr/bin/env python3
import json, os, pathlib, sys
args = sys.argv[1:]
state_path = pathlib.Path(os.environ["MOCK_STATE"])
state = json.loads(state_path.read_text())
c, b, tag = state["candidate"], state["before"], state["tag"]
if args[0] == "repo":
    print("olivergiangvu/aiostreams-alfred-addon")
    sys.exit()
endpoint = next(a for a in args if a.startswith("repos/"))
endpoint = endpoint.split("/", 3)[-1]
if "--method" in args:
    state["writes"].append(endpoint)
    if endpoint.startswith("releases/"):
        state["draft"] = False
    elif endpoint == "git/refs/heads/main":
        state["main"] = c
    else:
        sys.exit("unexpected write")
    state_path.write_text(json.dumps(state))
    print("mock write")
elif endpoint.startswith("compare/"):
    print("ahead")
elif endpoint.startswith("git/ref/heads/release/"):
    print(c)
elif endpoint == "git/ref/heads/main":
    print(state["main"])
elif endpoint.startswith("git/ref/tags/"):
    if "--include" in args:
        mode = state["tag_mode"]
        if mode == "exists":
            print("HTTP/2.0 200 OK")
            sys.exit(0)
        if mode == "network":
            sys.exit(1)
        print(f"HTTP/2.0 {mode} Error")
        sys.exit(1)
    if state["draft"]:
        sys.exit(1)
    print(c)
elif endpoint == "releases/latest":
    print(tag)
elif endpoint == "releases/42":
    if "--jq" not in args:
        print(json.dumps(dict(state["release"], draft=state["draft"])))
    elif args[-1] == ".draft":
        print(str(state["draft"]).lower())
    elif args[-1] == ".assets|length":
        print(len(state["release"]["assets"]))
    else:
        sys.exit("unexpected jq")
else:
    sys.exit("unexpected endpoint")
"""
MOCK_GIT = """#!/bin/sh
case "$*" in
  *"rev-parse HEAD") echo "$CANDIDATE" ;;
  *"status --porcelain"*) ;;
  *) exit 1 ;;
esac
"""

class FinalizerTests(unittest.TestCase):
    def run_case(self, *, tag_mode="404", already_public=False, main_behind=False,
                 mismatch=None, optimize=False, expected_success=True):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            scripts = root / "scripts"
            scripts.mkdir()
            shutil.copyfile(FINALIZER, scripts / FINALIZER.name)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            for name, source in {"gh": MOCK_GH, "git": MOCK_GIT}.items():
                p = bin_dir / name
                p.write_text(source)
                p.chmod(0o755)
            dist = root / "dist" / VERSION
            dist.mkdir(parents=True)
            with zipfile.ZipFile(dist / NAMES[0], "w") as archive:
                archive.writestr("info.plist", plistlib.dumps({"version": VERSION}))
                # Synthetic fat Mach-O architecture table; never a real installer.
                cpus = (0x01000007, 0x0100000c if mismatch != "arch" else 0x01000007)
                binary = struct.pack(">II", 0xcafebabe, 2)
                binary += b"".join(struct.pack(">IIIII", cpu, 0, 0, 0, 0) for cpu in cpus)
                archive.writestr("aio-preview", binary)
            (dist / NAMES[1]).write_text(f"Version: {VERSION}\nSource commit: {CANDIDATE}\nArchitectures: arm64, x86_64\n")
            for name in (NAMES[2], NAMES[4]):
                (dist / name).write_text("test fixture\n")
            (dist / NAMES[3]).write_text("".join(
                f"{hashlib.sha256((dist / name).read_bytes()).hexdigest()}  {name}\n"
                for name in NAMES if name != NAMES[3]))
            assets = []
            for name in NAMES:
                data = (dist / name).read_bytes()
                assets.append({"name": name, "size": len(data), "state": "uploaded",
                               "digest": "sha256:" + hashlib.sha256(data).hexdigest()})
            release = {"tag_name": TAG, "target_commitish": CANDIDATE,
                       "prerelease": False, "assets": assets}
            if mismatch == "digest":
                assets[0]["digest"] = "sha256:" + "0" * 64
            elif mismatch == "metadata":
                release["target_commitish"] = MAIN_BEFORE
            state = {"candidate": CANDIDATE, "before": MAIN_BEFORE, "tag": TAG,
                     "tag_mode": tag_mode, "draft": not already_public,
                     "main": CANDIDATE if already_public and not main_behind else MAIN_BEFORE,
                     "release": release, "writes": []}
            state_path = root / "state.json"
            state_path.write_text(json.dumps(state))
            env = dict(os.environ, PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
                       MOCK_STATE=str(state_path), CANDIDATE=CANDIDATE,
                       AIO_OWNER_RELEASE_APPROVED="1", AIO_DISTRIBUTION_RIGHTS_CONFIRMED="1",
                       PYTHONOPTIMIZE="1" if optimize else "0")
            result = subprocess.run(["bash", str(scripts / FINALIZER.name), VERSION,
                                     "42", CANDIDATE, MAIN_BEFORE],
                                    cwd=root, env=env, capture_output=True, text=True)
            writes = json.loads(state_path.read_text())["writes"]
            self.assertEqual(result.returncode == 0, expected_success, result.stdout + result.stderr)
            expected_writes = []
            if expected_success:
                if not already_public:
                    expected_writes.append("releases/42")
                if not already_public or main_behind:
                    expected_writes.append("git/refs/heads/main")
            self.assertEqual(writes, expected_writes, result.stdout + result.stderr)

    def test_verified_draft(self):
        self.run_case()

    def test_resume_public(self):
        self.run_case(already_public=True)

    def test_resume_public_before_main_advance(self):
        self.run_case(already_public=True, main_behind=True)

    def test_digest_with_optimized_python(self):
        self.run_case(mismatch="digest", optimize=True, expected_success=False)

    def test_metadata_with_optimized_python(self):
        self.run_case(mismatch="metadata", optimize=True, expected_success=False)

    def test_architecture_with_optimized_python(self):
        self.run_case(mismatch="arch", optimize=True, expected_success=False)

    def test_existing_tag_stops(self):
        self.run_case(tag_mode="exists", expected_success=False)

    def test_api_failures_stop(self):
        for mode in ("401", "403", "429", "500", "network"):
            with self.subTest(mode=mode):
                self.run_case(tag_mode=mode, expected_success=False)

if __name__ == "__main__":
    unittest.main(verbosity=2)
