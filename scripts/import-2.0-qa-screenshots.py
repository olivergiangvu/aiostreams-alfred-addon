#!/usr/bin/env python3
"""Import the reviewed 2.0 QA captures without relabelling them as Stable."""
import argparse
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
GALLERY = ROOT / "docs/screenshots"
CAPTURES = [
    ("21.35.48", "2.0.0-beta.2-continue-watching.webp", "Continue Watching", "Poster grid and resume progress."),
    ("19.43.28", "2.0.0-alpha.4.6-similar.webp", "More Like This", "Contextual recommendation grid; shortcut hints changed later."),
    ("21.35.38", "2.0.0-beta.2-filmography.webp", "Filmography", "Filtered credits and local paging."),
    ("18.47.05", "2.0.0-alpha.3.7-series-details.webp", "Series Details", "Season artwork and current-season selection."),
    ("17.57.30", "2.0.0-alpha.3.4-profile.webp", "Person Profile", "Biography and metadata reader; header navigation changed later."),
    ("17.24.09", "2.0.0-alpha.3.1-info.webp", "Cast and Metadata", "Early cast and copyable metadata layout; superseded by the final reader."),
    ("16.20.48", "2.0.0-alpha.1.4-searching.webp", "Cinematic Source Loading", "Backdrop, title context and cancel action."),
    ("16.07.32", "2.0.0-alpha.1.3-sources.webp", "Source Selection", "Technical metadata and copy icon; copy behavior was fixed in later builds."),
]
START = "<!-- BEGIN 2.0 QA CAPTURES -->"
END = "<!-- END 2.0 QA CAPTURES -->"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="Folder containing the original CleanShot WebP files")
    parser.add_argument("--apply", action="store_true", help="Copy reviewed images and update Markdown; does not commit or push")
    args = parser.parse_args()
    folder = args.directory.expanduser()
    plan = []
    for stamp, name, title, caption in CAPTURES:
        source = folder / f"CleanShot 2026-12-15 at {stamp}@2x.webp"
        dest = GALLERY / name
        if not source.is_file():
            parser.error(f"Missing original: {source}")
        data = source.read_bytes()
        if len(data) < 16 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
            parser.error(f"Not a WebP image: {source}")
        if dest.exists() and dest.read_bytes() != data:
            parser.error(f"Refusing to overwrite different image: {dest}")
        plan.append((source, dest, title, caption))
        print(f"{source.name} -> {dest.name}")
    if not args.apply:
        print("Dry run: no changes. Review images for private data and artwork rights, then rerun with --apply.")
        return
    gallery_path = GALLERY / "README.md"
    readme_path = ROOT / "README.md"
    gallery = gallery_path.read_text()
    readme = readme_path.read_text()
    block = [START, "## 2.0 feature illustrations (development QA)", "",
        "Authentic owner QA screenshots of features shipped in 2.0.0. The visible Alpha/Beta version labels are original. Layouts and shortcuts can differ from Stable; see the current user guide.", ""]
    for source, dest, title, caption in plan:
        version = dest.stem.rsplit("-", 1)[0]
        # The capture filename preserves the full build identifier.
        block += [f"### {title}", "", f"![{title}]({dest.name})", "", caption, ""]
    block += [END, ""]
    section = "\n".join(block)
    if START in gallery and END in gallery:
        before, rest = gallery.split(START, 1)
        _, after = rest.split(END, 1)
        gallery = before + section + after.lstrip("\n")
    elif "## Continue Watching" in gallery:
        gallery = gallery.replace("## Continue Watching", section + "\n## Continue Watching", 1)
    else:
        parser.error("Gallery layout changed; review manually.")
    gallery = gallery.replace("Additional authentic 2.0 development captures have been identified in owner QA uploads; original binary transfer is pending. They must retain their actual Alpha/Beta version labels and must not be presented as final stable screenshots.", "The 2.0 development captures below are authentic QA illustrations, not final Stable screenshots.")
    readme = readme.replace("![Continue Watching](docs/screenshots/rc2-continue-watching.webp)\n\n*Historical RC2 capture; not a v2.0.0 screenshot.*", "![Continue Watching](docs/screenshots/2.0.0-beta.2-continue-watching.webp)\n\n*Authentic 2.0 Beta.2 QA capture. See the [full screenshot gallery](docs/screenshots/README.md); the installed Stable layout may differ.*")
    readme = readme.replace("![Series details](docs/screenshots/preview3.15.1-series-details.webp)\n\n*Earlier interface capture showing title and season details.*", "![More Like This](docs/screenshots/2.0.0-alpha.4.6-similar.webp)\n\n*2.0 Alpha.4.6 QA capture; use the current shortcut table above.*")
    for source, dest, _, _ in plan:
        if not dest.exists():
            shutil.copyfile(source, dest)
    gallery_path.write_text(gallery)
    readme_path.write_text(readme)
    print("Imported all eight images and updated the gallery and README. Review git diff and the images before committing.")
if __name__ == "__main__":
    main()
