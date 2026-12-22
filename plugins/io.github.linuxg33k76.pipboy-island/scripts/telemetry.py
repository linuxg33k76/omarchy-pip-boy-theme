#!/usr/bin/env python3
"""Collect lightweight host telemetry for the Pip-Boy Dynamic Island STAT tab."""

import json
import os
import platform
import shutil
import sys
from pathlib import Path


def read_cpu(prev_total, prev_idle):
    try:
        with open("/proc/stat", "r", encoding="utf-8") as handle:
            first = handle.readline().split()
        if not first or first[0] != "cpu":
            return 0.0, 0, 0
        vals = [int(x) for x in first[1:9]]
        idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
        total = sum(vals)
        if prev_total is not None and prev_idle is not None and total > prev_total:
            dt = total - prev_total
            di = max(0, idle - prev_idle)
            pct = max(0.0, min(100.0, ((dt - di) / dt) * 100.0))
            return round(pct, 1), total, idle
        load1 = os.getloadavg()[0]
        cores = os.cpu_count() or 1
        return round(max(0.0, min(100.0, (load1 / cores) * 100.0)), 1), total, idle
    except Exception:
        return 0.0, 0, 0


def read_mem():
    info = {}
    try:
        with open("/proc/meminfo", "r", encoding="utf-8") as handle:
            for line in handle:
                parts = line.split()
                if len(parts) >= 2:
                    info[parts[0].rstrip(":")] = int(parts[1]) * 1024
    except Exception:
        return 0, 0, 0.0
    total = info.get("MemTotal", 0)
    avail = info.get("MemAvailable", info.get("MemFree", 0))
    used = max(0, total - avail)
    pct = (used / total * 100.0) if total > 0 else 0.0
    return total, used, round(pct, 1)


def _read_int(path):
    try:
        return int(path.read_text(encoding="utf-8").strip())
    except Exception:
        return None


def read_battery():
    ps = Path("/sys/class/power_supply")
    if not ps.is_dir():
        return False, 100, "AC", None
    for entry in sorted(ps.iterdir()):
        if not entry.name.startswith("BAT"):
            continue
        cap = _read_int(entry / "capacity")
        if cap is None:
            continue
        stat_file = entry / "status"
        try:
            status = stat_file.read_text(encoding="utf-8").strip() if stat_file.exists() else "Unknown"
        except Exception:
            status = "Unknown"

        eta_seconds = None
        st_lower = status.lower()
        if st_lower in ("discharging", "charging"):
            now_val = _read_int(entry / "energy_now")
            full_val = _read_int(entry / "energy_full")
            rate_val = _read_int(entry / "power_now")
            if now_val is None or full_val is None or rate_val is None:
                now_val = _read_int(entry / "charge_now")
                full_val = _read_int(entry / "charge_full")
                rate_val = _read_int(entry / "current_now")
            if now_val is not None and full_val is not None and rate_val is not None and rate_val > 0:
                rem = now_val if st_lower == "discharging" else max(0, full_val - now_val)
                secs = int((rem / rate_val) * 3600)
                if 0 < secs <= 99 * 3600:
                    eta_seconds = secs

        return True, max(0, min(100, cap)), status, eta_seconds
    return False, 100, "AC", None


def read_temp():
    best = None
    tz_root = Path("/sys/class/thermal")
    if tz_root.is_dir():
        for zone in sorted(tz_root.glob("thermal_zone*")):
            tfile = zone / "temp"
            type_file = zone / "type"
            try:
                ztype = type_file.read_text(encoding="utf-8").strip().lower() if type_file.exists() else ""
                raw = int(tfile.read_text(encoding="utf-8").strip())
                c = raw / 1000.0 if raw > 200 else float(raw)
                if -20.0 <= c <= 150.0:
                    if "x86_pkg" in ztype or "cpu" in ztype or "tctl" in ztype or "package" in ztype:
                        return round(c, 1)
                    if best is None or c > best:
                        best = c
            except Exception:
                continue
    return round(best, 1) if best is not None else None


def read_uptime():
    try:
        with open("/proc/uptime", "r", encoding="utf-8") as handle:
            return int(float(handle.read().split()[0]))
    except Exception:
        return 0


def main():
    prev_total = None
    prev_idle = None
    if len(sys.argv) >= 3:
        try:
            prev_total = int(float(sys.argv[1]))
            prev_idle = int(float(sys.argv[2]))
        except ValueError:
            prev_total = None
            prev_idle = None

    cpu_pct, cpu_total, cpu_idle = read_cpu(prev_total, prev_idle)
    mem_total, mem_used, mem_pct = read_mem()
    try:
        du = shutil.disk_usage("/")
        disk_total, disk_used = du.total, du.used
        disk_pct = round((du.used / du.total) * 100.0, 1) if du.total > 0 else 0.0
    except Exception:
        disk_total, disk_used, disk_pct = 0, 0, 0.0

    has_bat, bat_pct, bat_status, bat_eta = read_battery()
    uname = platform.uname()
    try:
        load1 = round(os.getloadavg()[0], 2)
    except Exception:
        load1 = 0.0

    payload = {
        "cpuPercent": cpu_pct,
        "cpuTotalTicks": cpu_total,
        "cpuIdleTicks": cpu_idle,
        "cpuCores": os.cpu_count() or 1,
        "load1": load1,
        "memTotalBytes": mem_total,
        "memUsedBytes": mem_used,
        "memPercent": mem_pct,
        "diskTotalBytes": disk_total,
        "diskUsedBytes": disk_used,
        "diskPercent": disk_pct,
        "hasBattery": has_bat,
        "batteryPercent": bat_pct,
        "batteryStatus": bat_status,
        "batteryEtaSeconds": bat_eta,
        "tempC": read_temp(),
        "uptimeSeconds": read_uptime(),
        "kernel": uname.release,
        "arch": uname.machine,
        "hostname": uname.node,
    }
    print(json.dumps(payload, separators=(",", ":")))


if __name__ == "__main__":
    main()
