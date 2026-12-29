#!/usr/bin/env python3
"""Verify separately approved local release bytes; optionally match a GitHub release JSON."""
import argparse
import hashlib
import json
import plistlib
import re
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUNDLE = "local.alfred.aiostreams-addon.preview"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verified_assets(version, commit, installer_sha, manifest_sha):
    require(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version), "Invalid version")
    require(re.fullmatch(r"[0-9a-f]{40}", commit), "Invalid source SHA")
    for digest in (installer_sha, manifest_sha):
        require(re.fullmatch(r"[0-9a-f]{64}", digest), "Invalid approved SHA256")
    dist = ROOT / "dist" / version
    installer = f"AIOStreams-Addon-{version}.alfredworkflow"
    names = {installer, "BUILD-INFO.txt", "RELEASE-NOTES.md", "SHA256SUMS.txt", "THIRD-PARTY-NOTICES.md"}
    require(dist.is_dir() and not dist.is_symlink(), "Universal release directory missing or symlink")
    entries = {p.name: p for p in dist.iterdir()}
    require(set(entries) == names, "Unexpected local inventory")
    data = {}
    for name, path in entries.items():
        require(path.is_file() and not path.is_symlink(), "Invalid local asset: " + name)
        data[name] = path.read_bytes()
        require(data[name], "Empty local asset: " + name)
    digests = {name: hashlib.sha256(content).hexdigest() for name, content in data.items()}
    require(digests[installer] == installer_sha, "Installer differs from owner-approved SHA256")
    require(digests["SHA256SUMS.txt"] == manifest_sha, "Checksum manifest differs from owner-approved SHA256")
    checksums = {}
    for line in data["SHA256SUMS.txt"].decode("utf-8").splitlines():
        m = re.fullmatch(r"([0-9a-f]{64})  ([^/\\]+)", line)
        require(m is not None, "Invalid checksum manifest entry")
        digest, name = m.groups()
        require(name not in checksums and name in names - {"SHA256SUMS.txt"}, "Unexpected or duplicate checksum entry")
        checksums[name] = digest
    require(set(checksums) == names - {"SHA256SUMS.txt"}, "Incomplete checksum manifest")
    for name, digest in checksums.items():
        require(digests[name] == digest, "Checksum mismatch: " + name)
    info = data["BUILD-INFO.txt"].decode("utf-8").splitlines()
    for field in (f"Version: {version}", f"Source commit: {commit}", "Architectures: arm64, x86_64"):
        key = field.split(":", 1)[0] + ":"
        require([line for line in info if line.startswith(key)] == [field], "Build info mismatch: " + key)
    # The canonical Mac builder additionally validates lipo slices, signing and the runtime archive.
    # Validate ZIP integrity and both actual slice headers/ranges here, not just the fat CPU table.
    import io
    with zipfile.ZipFile(io.BytesIO(data[installer])) as archive:
        require(archive.testzip() is None, "Corrupt workflow archive")
        for name in ("info.plist", "aio-preview"):
            require(archive.namelist().count(name) == 1, "Missing or ambiguous archive member: " + name)
        metadata = plistlib.loads(archive.read("info.plist"))
        require(metadata.get("version") == version, "Workflow version mismatch")
        require(metadata.get("bundleid") == BUNDLE, "Workflow bundle identity mismatch")
        binary = archive.read("aio-preview")
        require(len(binary) >= 48 and binary[:4] == bytes.fromhex("cafebabe"), "Invalid universal binary")
        require(struct.unpack_from(">I", binary, 4)[0] == 2, "Invalid universal architecture count")
        slices = []
        for i in range(2):
            cpu, _, offset, size, align = struct.unpack_from(">IIIII", binary, 8 + i * 20)
            require(align <= 30 and offset % (1 << align) == 0 and offset >= 48
                    and size >= 32 and offset + size <= len(binary), "Invalid Mach-O slice range")
            # lipo emits little-endian 64-bit Mach-O slices for both architectures.
            magic, slice_cpu = struct.unpack_from("<II", binary, offset)
            require(magic == 0xfeedfacf and slice_cpu == cpu, "Invalid Mach-O slice header")
            slices.append((cpu, offset, offset + size))
        require({s[0] for s in slices} == {0x01000007, 0x0100000c}, "Wrong universal architectures")
        ordered = sorted(slices, key=lambda s: s[1])
        require(ordered[0][2] <= ordered[1][1], "Overlapping Mach-O slices")
    return {name: (len(data[name]), digests[name]) for name in names}


def verify_remote(release, expected, version, commit, release_id, state):
    require(release.get("id") == release_id and release.get("tag_name") == "v" + version
            and release.get("target_commitish") == commit and release.get("prerelease") is False,
            "Release metadata mismatch")
    draft = release.get("draft")
    require(type(draft) is bool, "Invalid draft state")
    require(state == "any" or draft == (state == "draft"), "Unexpected release state")
    assets = release.get("assets")
    require(isinstance(assets, list) and len(assets) == len(expected) == 5, "Remote asset count mismatch")
    require({asset.get("name") for asset in assets} == set(expected), "Remote asset names mismatch")
    for asset in assets:
        name = asset["name"]
        size, digest = expected[name]
        require(asset.get("state") == "uploaded", "Asset not uploaded: " + name)
        require(asset.get("size") == size, "Asset size mismatch: " + name)
        require(asset.get("digest") == "sha256:" + digest, "Asset digest mismatch: " + name)
        print("PASS remote asset", name, file=sys.stderr)
    if not draft and release.get("immutable") is not True:
        print("NOTICE: GitHub does not report this release as immutable; digest checks are point-in-time.", file=sys.stderr)
    return "draft" if draft else "public"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("candidate_sha")
    parser.add_argument("approved_installer_sha256")
    parser.add_argument("approved_manifest_sha256")
    parser.add_argument("--release-id", type=int, help="Verify JSON supplied on stdin")
    parser.add_argument("--state", choices=("any", "draft", "public"), default="any")
    args = parser.parse_args()
    try:
        expected = verified_assets(args.version, args.candidate_sha, args.approved_installer_sha256,
                                   args.approved_manifest_sha256)
        print("PASS approved local installer, manifest, four checksums, bundle identity and both Mach-O slices", file=sys.stderr)
        if args.release_id is not None:
            print(verify_remote(json.load(sys.stdin), expected, args.version, args.candidate_sha,
                                args.release_id, args.state))
        else:
            require(args.state == "any", "State requires release ID")
            print("PASS local release verification; no GitHub writes")
    except (OSError, ValueError, TypeError, KeyError, AttributeError, IndexError, struct.error, zipfile.BadZipFile, plistlib.InvalidFileException) as error:
        sys.exit("STOP: " + str(error))


if __name__ == "__main__":
    main()
