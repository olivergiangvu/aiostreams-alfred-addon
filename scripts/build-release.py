#!/usr/bin/env python3
"""Build a versioned release bundle; never tag, upload or publish it."""
import hashlib
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from preview.build import VERSION, BUNDLE

def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    if sys.platform != "darwin":
        raise SystemExit("A release requires macOS and the Xcode command line tools.")
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", VERSION):
        raise SystemExit("Release requires a final numeric version: " + VERSION)
    notes = ROOT / "docs" / ("RELEASE-NOTES-" + VERSION + ".md")
    if not notes.is_file():
        raise SystemExit("Missing versioned release notes: " + str(notes))
    if subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT, text=True).strip():
        raise SystemExit("Release build requires a clean tracked checkout; commit or stash changes first.")
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    dist = ROOT / "dist"
    target = dist / VERSION
    if target.exists() or target.is_symlink():
        raise SystemExit("Release output already exists; verify and promote the exact package: " + str(target))
    subprocess.run([sys.executable, str(ROOT / "build.py")], cwd=ROOT, check=True)
    package = ROOT / ".build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow"
    with ZipFile(package) as archive:
        if archive.testzip() is not None:
            raise RuntimeError("Invalid workflow archive")
        metadata = plistlib.loads(archive.read("info.plist"))
        if metadata["version"] != VERSION or metadata["bundleid"] != BUNDLE:
            raise RuntimeError("Unexpected version or bundle identity")
    dist.mkdir(exist_ok=True)
    if target.exists() or target.is_symlink():
        raise SystemExit("Release output appeared during build: " + str(target))
    with tempfile.TemporaryDirectory(prefix=".release-", dir=dist) as tmp:
        stage = Path(tmp) / VERSION
        stage.mkdir()
        installer = stage / ("AIOStreams-Addon-" + VERSION + ".alfredworkflow")
        shutil.copyfile(package, installer)
        if sha256(package) != sha256(installer):
            raise RuntimeError("Installer copy mismatch")
        shutil.copyfile(ROOT / "docs/THIRD-PARTY-NOTICES.md", stage / "THIRD-PARTY-NOTICES.md")
        shutil.copyfile(notes, stage / "RELEASE-NOTES.md")
        (stage / "BUILD-INFO.txt").write_text(
            "Version: " + VERSION + "\nSource commit: " + commit +
            "\nArchitectures: arm64, x86_64\nSigning: ad-hoc (not notarized)\n", encoding="utf-8")
        assets = sorted(stage.iterdir())
        (stage / "SHA256SUMS.txt").write_text(
            "".join(sha256(p) + "  " + p.name + "\n" for p in assets), encoding="utf-8")
        if target.exists():
            raise RuntimeError("Release output appeared during build")
        os.rename(stage, target)
    print("Verified release files:", target)
    print("No Git tag, release or public upload created.")

if __name__ == "__main__":
    main()
