#!/usr/bin/env python3
"""Ensure pinned LineageOS revisions in blueos-pinned.xml are fetched and checked out cleanly."""

import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


def run(cmd: list[str], cwd: Path, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=cwd, check=check, text=True)


def main() -> int:
    rom_dir = Path(sys.argv[1]).resolve()
    pinned_xml = rom_dir / "vendor/blueos/manifests/blueos-pinned.xml"
    if not pinned_xml.is_file():
        print(f"No pinned manifest found at {pinned_xml}, skipping.")
        return 0

    tree = ET.parse(pinned_xml)
    for elem in tree.getroot().findall("extend-project"):
        rel_path = elem.attrib.get("path")
        rev = elem.attrib.get("revision")
        if not rel_path or not rev:
            continue

        proj_dir = rom_dir / rel_path
        if not proj_dir.is_dir():
            print(f"Warning: project directory missing: {rel_path}")
            continue

        print(f"==> Pinning {rel_path} to {rev}...")
        # Fetch enough history around rev so git am --3way has merge-base context.
        res = run(["git", "fetch", "--depth=50", "github", rev], cwd=proj_dir, check=False)
        if res.returncode != 0:
            res = run(["git", "fetch", "--depth=50", "origin", rev], cwd=proj_dir, check=False)
        if res.returncode != 0:
            run(["git", "fetch", "--unshallow"], cwd=proj_dir, check=False)
        run(["git", "checkout", "-f", rev], cwd=proj_dir, check=True)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
