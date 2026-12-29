#!/usr/bin/env python3
"""Offline release safety regression tests; Git and GitHub are entirely mocked."""
import hashlib
import json
import os
import pathlib
import plistlib
import shutil
import runpy
import sys
import types
from unittest import mock
import struct
import subprocess
import tempfile
import unittest
import zipfile

SCRIPTS = pathlib.Path(__file__).resolve().parent
CANDIDATE = "a" * 40
MAIN_BEFORE = "b" * 40
VERSION = "9.9.9"
TAG = "v" + VERSION
BUNDLE = "local.alfred.aiostreams-addon.preview"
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
endpoint = next(a for a in args if a.startswith("repos/")).split("/", 3)[-1]
if "--method" in args:
    state["writes"].append(endpoint)
    if endpoint == "releases/42":
        state["draft"] = False
        if state["mutation"] == "after-publish":
            state["release"]["assets"][0]["digest"] = "sha256:" + "0" * 64
    elif endpoint == "git/refs/heads/main":
        if "force=false" not in args:
            sys.exit("unexpected forced update")
        state["main"] = c
        if state["mutation"] == "after-main":
            state["release"]["assets"][0]["digest"] = "sha256:" + "0" * 64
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
    print(str(99 if state["mutation"] == "latest-id" else 42) + "\t" + tag)
elif endpoint == "releases/42":
    if "--jq" in args:
        sys.exit("unexpected partial release verification")
    print(json.dumps(dict(state["release"], draft=state["draft"])))
    if state["mutation"] == "remote-partial-failure" or (state["mutation"] == "public-partial-failure" and not state["draft"]):
        sys.exit(1)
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


def sha(data):
    return hashlib.sha256(data).hexdigest()


def write_installer(path, *, bad_arch=False, bad_slice=False, bad_bundle=False, variant=0):
    # Synthetic fat binary including real slice-header structures; NOT an executable.
    cpus = (0x01000007, 0x01000007 if bad_arch else 0x0100000c)
    offsets = (48, 80)
    binary = struct.pack(">II", 0xcafebabe, 2)
    binary += b"".join(struct.pack(">IIIII", cpu, 0, offset, 32, 0)
                       for cpu, offset in zip(cpus, offsets))
    binary += b"".join(struct.pack("<8I", 0xfeedfacf, 0 if bad_slice else cpu, 0, 2, 0, 0, 0, variant)
                       for cpu in cpus)
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("info.plist", plistlib.dumps({"version": VERSION,
                         "bundleid": "bad.bundle" if bad_bundle else BUNDLE}))
        archive.writestr("aio-preview", binary)


def write_manifest(dist):
    (dist / NAMES[3]).write_text("".join(
        f"{sha((dist / name).read_bytes())}  {name}\n" for name in NAMES if name != NAMES[3]))


class FinalizerTests(unittest.TestCase):
    def run_case(self, *, tag_mode="404", already_public=False, main_behind=False,
                 mismatch=None, optimize=False, mutation=None, expected_success=True, expected_writes=None):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            scripts = root / "scripts"
            scripts.mkdir()
            for name in ("finalize-local-release.sh", "verify-local-release.py"):
                shutil.copyfile(SCRIPTS / name, scripts / name)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            for name, source in {"gh": MOCK_GH, "git": MOCK_GIT}.items():
                p = bin_dir / name
                p.write_text(source)
                p.chmod(0o755)
            dist = root / "dist" / VERSION
            dist.mkdir(parents=True)
            write_installer(dist / NAMES[0], bad_arch=mismatch == "arch", bad_slice=mismatch == "slice",
                            bad_bundle=mismatch == "bundle")
            (dist / NAMES[1]).write_text(f"Version: {VERSION}\nSource commit: {CANDIDATE}\nArchitectures: arm64, x86_64\n")
            for name in (NAMES[2], NAMES[4]):
                (dist / name).write_text("test fixture\n")
            write_manifest(dist)
            if mismatch == "manifest-missing":
                p = dist / NAMES[3]
                p.write_text("".join(p.read_text().splitlines(keepends=True)[:-1]))
            elif mismatch == "manifest-duplicate":
                p = dist / NAMES[3]
                p.write_text(p.read_text() + p.read_text().splitlines(keepends=True)[0])
            elif mismatch == "manifest-path":
                p = dist / NAMES[3]
                p.write_text(p.read_text().replace("  BUILD-INFO.txt", "  ../BUILD-INFO.txt"))
            approved_installer = sha((dist / NAMES[0]).read_bytes())
            approved_manifest = sha((dist / NAMES[3]).read_bytes())
            # Both local and remote may match replacement bytes but may not match independent approval.
            if mismatch == "replaced-installer":
                write_installer(dist / NAMES[0], variant=1)
                write_manifest(dist)
            elif mismatch == "replaced-manifest":
                (dist / NAMES[2]).write_text("changed notes\n")
                write_manifest(dist)
            elif mismatch == "wrong-local-checksum":
                (dist / NAMES[2]).write_text("changed notes\n")
            assets = []
            for name in NAMES:
                data = (dist / name).read_bytes()
                assets.append({"name": name, "size": len(data), "state": "uploaded",
                               "digest": "sha256:" + sha(data)})
            release = {"id": 42, "tag_name": TAG, "target_commitish": CANDIDATE,
                       "prerelease": False, "assets": assets, "immutable": False}
            if mismatch == "digest":
                assets[0]["digest"] = "sha256:" + "0" * 64
            elif mismatch == "metadata":
                release["target_commitish"] = MAIN_BEFORE
            elif mismatch == "release-id":
                release["id"] = 99
            elif mismatch == "asset-size":
                assets[0]["size"] += 1
            elif mismatch == "asset-name":
                assets[0]["name"] = "unexpected.alfredworkflow"
            elif mismatch == "extra-inventory":
                (dist / "extra").mkdir()
            elif mismatch == "symlink":
                p = dist / NAMES[2]
                p.rename(root / "external-notes")
                p.symlink_to(root / "external-notes")
            state = {"candidate": CANDIDATE, "before": MAIN_BEFORE, "tag": TAG,
                     "tag_mode": tag_mode, "draft": not already_public,
                     "main": CANDIDATE if already_public and not main_behind else MAIN_BEFORE,
                     "release": release, "writes": [], "mutation": mutation}
            state_path = root / "state.json"
            state_path.write_text(json.dumps(state))
            env = dict(os.environ, PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
                       MOCK_STATE=str(state_path), CANDIDATE=CANDIDATE,
                       AIO_OWNER_RELEASE_APPROVED="0" if mismatch == "no-approval" else "1",
                       AIO_DISTRIBUTION_RIGHTS_CONFIRMED="0" if mismatch == "no-rights" else "1",
                       PYTHONOPTIMIZE="1" if optimize else "0")
            result = subprocess.run(["bash", str(scripts / "finalize-local-release.sh"), VERSION,
                                     "42", CANDIDATE, MAIN_BEFORE, approved_installer, approved_manifest],
                                    cwd=root, env=env, capture_output=True, text=True)
            writes = json.loads(state_path.read_text())["writes"]
            report = result.stdout + result.stderr
            self.assertEqual(result.returncode == 0, expected_success, report)
            self.assertEqual("SUCCESS:" in report, expected_success, report)
            if expected_writes is None:
                expected_writes = []
                if expected_success:
                    if not already_public:
                        expected_writes.append("releases/42")
                    if not already_public or main_behind:
                        expected_writes.append("git/refs/heads/main")
            self.assertEqual(writes, expected_writes, report)

    def test_existing_dist_refuses_before_rebuild(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "dist" / VERSION).mkdir(parents=True)
            (root / "docs").mkdir()
            (root / "docs" / f"RELEASE-NOTES-{VERSION}.md").write_text("test")
            with mock.patch.dict(sys.modules, {"preview": types.ModuleType("preview"),
                                 "preview.build": types.SimpleNamespace(VERSION=VERSION, BUNDLE=BUNDLE)}):
                entry = runpy.run_path(str(SCRIPTS / "build-release.py"))["main"]
            entry.__globals__["ROOT"] = root
            with mock.patch.object(sys, "platform", "darwin"), mock.patch("subprocess.run") as build, mock.patch("subprocess.check_output", return_value=""):
                with self.assertRaisesRegex(SystemExit, "Release output already exists"):
                    entry()
                build.assert_not_called()

    def test_verified_draft(self): self.run_case()
    def test_resume_public(self): self.run_case(already_public=True)
    def test_resume_public_before_main_advance(self): self.run_case(already_public=True, main_behind=True)
    def test_digest_with_optimized_python(self): self.run_case(mismatch="digest", optimize=True, expected_success=False)
    def test_metadata_with_optimized_python(self): self.run_case(mismatch="metadata", optimize=True, expected_success=False)
    def test_architecture_with_optimized_python(self): self.run_case(mismatch="arch", optimize=True, expected_success=False)
    def test_wrong_slice_header(self): self.run_case(mismatch="slice", expected_success=False)
    def test_wrong_workflow_identity(self): self.run_case(mismatch="bundle", expected_success=False)
    def test_existing_tag_stops(self): self.run_case(tag_mode="exists", expected_success=False)
    def test_api_failures_stop(self):
        for mode in ("401", "403", "429", "500", "network"):
            with self.subTest(mode=mode):
                self.run_case(tag_mode=mode, expected_success=False)
    def test_approved_installer_pin(self): self.run_case(mismatch="replaced-installer", expected_success=False)
    def test_approved_manifest_pin(self): self.run_case(mismatch="replaced-manifest", expected_success=False)
    def test_incomplete_manifest(self): self.run_case(mismatch="manifest-missing", expected_success=False)
    def test_duplicate_manifest_entry(self): self.run_case(mismatch="manifest-duplicate", expected_success=False)
    def test_manifest_path_escape(self): self.run_case(mismatch="manifest-path", expected_success=False)
    def test_local_checksum(self): self.run_case(mismatch="wrong-local-checksum", expected_success=False)
    def test_release_id(self): self.run_case(mismatch="release-id", expected_success=False)
    def test_asset_size(self): self.run_case(mismatch="asset-size", expected_success=False)
    def test_asset_name(self): self.run_case(mismatch="asset-name", expected_success=False)
    def test_local_inventory(self): self.run_case(mismatch="extra-inventory", expected_success=False)
    def test_local_symlink(self): self.run_case(mismatch="symlink", expected_success=False)
    def test_owner_gate(self): self.run_case(mismatch="no-approval", expected_success=False)
    def test_rights_gate(self): self.run_case(mismatch="no-rights", expected_success=False)
    def test_post_publish_mutation_blocks_main(self):
        self.run_case(mutation="after-publish", expected_success=False, expected_writes=["releases/42"])
    def test_post_main_mutation_detected(self):
        self.run_case(mutation="after-main", expected_success=False,
                      expected_writes=["releases/42", "git/refs/heads/main"])
    def test_latest_id_mismatch_blocks_main(self):
        self.run_case(mutation="latest-id", expected_success=False, expected_writes=["releases/42"])
    def test_api_exit_nonzero_even_with_valid_payload(self):
        self.run_case(mutation="remote-partial-failure", expected_success=False)
    def test_public_api_exit_nonzero_blocks_main(self):
        self.run_case(mutation="public-partial-failure", expected_success=False, expected_writes=["releases/42"])
    def test_bad_published_digest_no_writes(self):
        self.run_case(already_public=True, main_behind=True, mismatch="digest", expected_success=False)


if __name__ == "__main__":
    unittest.main(verbosity=2)
