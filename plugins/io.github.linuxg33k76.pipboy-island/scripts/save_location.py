#!/usr/bin/env python3
"""Atomically persist the Pip-Boy Island MAP location preference."""

import json
import os
import sys
import tempfile
from pathlib import Path

STATE_PATH = Path.home() / ".local" / "state" / "omarchy" / "pipboy-island-location.json"


def atomic_write(payload):
    STATE_PATH.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".pipboy-loc-", dir=str(STATE_PATH.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(payload, handle, separators=(",", ":"))
            handle.write("\n")
        os.replace(tmp_path, STATE_PATH)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    mode = sys.argv[1].strip().lower()
    if mode == "auto":
        atomic_write({"mode": "auto"})
    elif mode == "clear":
        try:
            STATE_PATH.unlink()
        except FileNotFoundError:
            pass
    elif mode == "custom" and len(sys.argv) >= 6:
        name = sys.argv[2].strip()[:64]
        country = sys.argv[3].strip().upper()[:8]
        try:
            lat = float(sys.argv[4])
            lon = float(sys.argv[5])
        except ValueError:
            sys.exit(1)
        if not (-90.0 <= lat <= 90.0 and -180.0 <= lon <= 180.0):
            sys.exit(1)
        atomic_write({
            "mode": "custom",
            "name": name,
            "country": country,
            "latitude": round(lat, 5),
            "longitude": round(lon, 5),
        })
    else:
        sys.exit(1)


if __name__ == "__main__":
    main()
