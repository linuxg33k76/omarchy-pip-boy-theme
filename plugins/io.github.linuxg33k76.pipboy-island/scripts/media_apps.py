#!/usr/bin/env python3
"""Discover installed media player shortcuts (.desktop entries) for the Pip-Boy RADIO tab."""

import configparser
import json
import os
import shlex
import shutil
from pathlib import Path

LIMIT = 12

DESKTOP_DIRS = [
    Path.home() / ".local" / "share" / "applications",
    Path.home() / ".local" / "share" / "flatpak" / "exports" / "share" / "applications",
    Path("/var/lib/flatpak/exports/share/applications"),
    Path("/usr/local/share/applications"),
    Path("/usr/share/applications"),
]

# Lower number = higher priority on the Pip-Boy radio dial.
PRIORITY_RULES = [
    (0, ("cliamp",)),
    (1, ("spotify",)),
    (2, ("apple music", "applemusic", "chrome-blgdilankhbcpipclgpdndahbehalgkh")),
    (3, ("youtube music", "ytmusic", "pear-desktop")),
    (4, ("flowtunes",)),
    (5, ("tidal", "deezer", "qobuz", "soundcloud", "pandora", "iheart", "tunein")),
    (6, ("feishin", "sonixd", "plexamp", "plex", "jellyfin", "navidrome", "amberol", "rhythmbox", "strawberry", "clementine", "cmus", "ncmpcpp", "elisa", "lollypop", "gapless", "musikcube", "audacious", "deadbeef")),
    (7, ("vlc", "mpv", "celluloid", "haruna", "smplayer")),
    (8, ("omaview", "media viewer")),
]

EXCLUDE_TOKENS = (
    "qv4l2", "qvidcap", "obsproject", "obs studio", "kdenlive", "omacut",
    "monologue", "audacity", "pavucontrol", "easyeffects", "alsamixer",
    "helvum", "qjackctl", "blender", "gimp", "handbrake", "makemkv",
    "video trimmer", "audio editor", "audiovideoediting", "recorder",
    "screencast", "screenrecord", "webcam", "camera", "mixer", "volume",
    "equalizer", "converter", "encoder", "tagger", "picard", "kid3",
)

FREQUENCIES = [
    "91.5", "93.1", "94.7", "96.3", "98.3", "99.9",
    "101.9", "103.5", "104.9", "106.1", "107.5", "108.0",
]


def match_priority(name_l, desk_l, exec_l, cats_l):
    hay = f"{name_l} {desk_l} {exec_l}"
    for prio, tokens in PRIORITY_RULES:
        if any(tok in hay for tok in tokens):
            return prio

    cat_tokens = {c.strip() for c in cats_l.split(";") if c.strip()}
    if "player" in cat_tokens and ({"music", "audio", "audiovideo"} & cat_tokens):
        return 10
    if "music" in cat_tokens and "audiovideo" in cat_tokens:
        return 11
    return None


def safe_first_exec(raw_exec):
    if not raw_exec:
        return ""
    try:
        tokens = shlex.split(raw_exec)
    except ValueError:
        tokens = raw_exec.split()
    for tok in tokens:
        if tok == "env" or "=" in tok or tok.startswith("%"):
            continue
        return tok
    return ""


def is_excluded(name_l, desk_l, exec_l, cats_l):
    hay = f"{name_l} {desk_l} {exec_l} {cats_l}"
    return any(tok in hay for tok in EXCLUDE_TOKENS)


def discover():
    seen_desktop_ids = set()
    seen_names = set()
    found = []

    for root in DESKTOP_DIRS:
        if not root.is_dir():
            continue
        for entry in sorted(root.glob("*.desktop")):
            desktop_id = entry.stem
            if desktop_id in seen_desktop_ids:
                continue
            seen_desktop_ids.add(desktop_id)

            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(entry, encoding="utf-8")
            except Exception:
                continue
            if "Desktop Entry" not in cp:
                continue

            de = cp["Desktop Entry"]
            if de.get("Type", "Application").strip() != "Application":
                continue
            if de.get("NoDisplay", "").lower() == "true" or de.get("Hidden", "").lower() == "true":
                continue

            name = de.get("Name", "").strip()
            if not name:
                continue
            name_l = name.lower()
            desk_l = desktop_id.lower()
            raw_exec = de.get("Exec", "").strip()
            exec_bin = safe_first_exec(raw_exec)
            exec_l = exec_bin.lower()
            cats = de.get("Categories", "").strip()
            cats_l = cats.lower()

            if is_excluded(name_l, desk_l, exec_l, cats_l):
                continue

            prio = match_priority(name_l, desk_l, exec_l, cats_l)
            if prio is None:
                continue

            if name_l in seen_names:
                continue

            # Ensure the executable exists when launching a bare binary.
            if exec_bin and not exec_bin.startswith("/") and shutil.which(exec_bin) is None:
                continue
            if exec_bin.startswith("/") and not os.path.exists(exec_bin):
                continue

            is_tui = de.get("Terminal", "").lower() == "true"
            is_web = ("google-chrome" in exec_l or "chromium" in exec_l or "brave" in exec_l or "firefox" in exec_l) and "--app" in raw_exec.lower()
            kind = "tui" if is_tui else ("web" if is_web else "gui")

            comment = de.get("GenericName", "").strip() or de.get("Comment", "").strip()
            if not comment:
                comment = "Web Radio" if is_web else ("Terminal Player" if is_tui else "Media Player")

            seen_names.add(name_l)
            found.append({
                "priority": prio,
                "name": name,
                "desktopId": desktop_id,
                "exec": exec_bin if is_tui else "",
                "kind": kind,
                "subtitle": comment,
            })

    found.sort(key=lambda x: (x["priority"], x["name"].lower()))
    out = []
    for idx, item in enumerate(found[:LIMIT]):
        item.pop("priority", None)
        item["freq"] = FREQUENCIES[idx] if idx < len(FREQUENCIES) else "108.0"
        out.append(item)
    return out


def main():
    print(json.dumps({"items": discover()}, separators=(",", ":")))


if __name__ == "__main__":
    main()
