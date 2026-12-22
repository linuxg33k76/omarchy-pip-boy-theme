#!/usr/bin/env python3
"""Collect up to 12 recent user files safely from recently-used.xbel and home dirs."""

import json
import os
import urllib.parse
import xml.etree.ElementTree as ET
from datetime import datetime
from pathlib import Path

SKIP_DIRS = {
    ".git", "node_modules", "build", "target", "__pycache__",
    ".cache", ".venv", "dist", "CMakeFiles",
}
SCAN_DIRS = ["Work", "Documents", "Downloads", "Pictures", "Videos", "Projects", "Desktop", "Games"]
MAX_FILES = 1500
MAX_DEPTH = 3
LIMIT = 12


def parse_iso_ts(raw):
    if not raw:
        return 0.0
    try:
        return datetime.fromisoformat(raw.replace("Z", "+00:00")).timestamp()
    except Exception:
        return 0.0


def add_item(items, path_str, mtime, source):
    if not path_str or not path_str.startswith("/") or len(path_str) > 512:
        return
    if any(ord(ch) < 32 or ord(ch) == 127 for ch in path_str):
        return
    try:
        st = os.stat(path_str)
    except OSError:
        return
    if not os.path.isfile(path_str):
        return
    ts = max(float(mtime or 0.0), float(st.st_mtime))
    prev = items.get(path_str)
    if prev and prev["mtime"] >= ts:
        return
    items[path_str] = {
        "path": path_str,
        "name": os.path.basename(path_str),
        "sizeBytes": int(st.st_size),
        "mtime": ts,
        "source": source,
    }


def read_xbel(home, items):
    xbel = home / ".local" / "share" / "recently-used.xbel"
    if not xbel.is_file():
        return
    try:
        tree = ET.parse(xbel)
        root = tree.getroot()
    except Exception:
        return
    for bm in root.iter():
        if not bm.tag.endswith("bookmark"):
            continue
        href = bm.attrib.get("href", "")
        if not href.startswith("file://"):
            continue
        parsed = urllib.parse.urlparse(href)
        path_str = urllib.parse.unquote(parsed.path)
        ts = max(
            parse_iso_ts(bm.attrib.get("visited")),
            parse_iso_ts(bm.attrib.get("modified")),
            parse_iso_ts(bm.attrib.get("added")),
        )
        add_item(items, path_str, ts, "xbel")


def walk_home(home, items):
    visited = 0
    # Top-level regular files in ~
    try:
        with os.scandir(home) as it:
            for entry in it:
                if visited >= MAX_FILES:
                    return
                if entry.name.startswith("."):
                    continue
                if entry.is_file(follow_symlinks=False):
                    visited += 1
                    add_item(items, entry.path, 0.0, "home")
    except OSError:
        pass

    for name in SCAN_DIRS:
        base = home / name
        if not base.is_dir():
            continue
        base_depth = len(base.parts)
        for root, dirs, files in os.walk(base, followlinks=False):
            depth = len(Path(root).parts) - base_depth
            if depth >= MAX_DEPTH:
                dirs[:] = []
            else:
                dirs[:] = [d for d in dirs if not d.startswith(".") and d not in SKIP_DIRS]
            for fname in files:
                if visited >= MAX_FILES:
                    return
                if fname.startswith("."):
                    continue
                visited += 1
                fpath = os.path.join(root, fname)
                if os.path.islink(fpath):
                    continue
                add_item(items, fpath, 0.0, "fs")


def main():
    home = Path.home()
    items = {}
    read_xbel(home, items)
    walk_home(home, items)
    ranked = sorted(items.values(), key=lambda x: x["mtime"], reverse=True)[:LIMIT]
    print(json.dumps({"items": ranked}, separators=(",", ":")))


if __name__ == "__main__":
    main()
