"""Validate one BR_PROBE log from stdin and emit phase measurements as CSV."""
import csv
import re
import sys


def samples(lines):
    phases = ["baseline"]
    for i in range(1, 6):
        phases.extend(f"{step}_{i}" for step in ("map", "after_map", "web", "after_web"))
    phases.extend(["cache_full", "home_5s", "home_30s"])
    pattern = re.compile(
        r"BR_PROBE (\w+) anonKiB=(\d+) swapKiB=(\d+) totalKiB=(\d+) "
        r"entries=(\d+) flutterBytes=(\d+) pausedMs=(\d+)"
    )
    rows = []
    for line in lines:
        start = line.find("BR_PROBE ")
        if start < 0:
            continue
        sample = line[start:].strip()
        if sample == "BR_PROBE ready":
            continue
        match = pattern.fullmatch(sample)
        if not match:
            raise ValueError(f"Malformed sample: {sample[:80]}")
        rows.append(match.groups())
    if [row[0] for row in rows] != phases:
        raise ValueError("Expected exactly one complete run in order")
    # A cached-app freezer or a slow device delays background samples; such a run is not comparable.
    windows = {"home_5s": (4900, 6500), "home_30s": (29900, 32000)}
    for phase, anon, swap, total, entries, decoded, paused in rows:
        if int(anon) + int(swap) != int(total):
            raise ValueError(f"Inconsistent memory totals at {phase}")
        if phase == "cache_full" and (int(entries) != 12 or int(decoded) < 8 * 1024**2):
            raise ValueError("Cache fixture did not reach target")
        if phase.startswith("home_") and (int(entries) or int(decoded)):
            raise ValueError(f"Cache still populated at {phase}")
        low, high = windows.get(phase, (0, 0))
        if not low <= int(paused) <= high:
            raise ValueError(f"Sample taken at the wrong time at {phase}: {paused} ms after pause")
    return rows


if __name__ == "__main__":
    data = samples(sys.stdin)
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["phase", "anon_kib", "swap_kib", "anon_swap_kib", "entries", "flutter_bytes", "paused_ms"])
    writer.writerows(data)
