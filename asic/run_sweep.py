#!/usr/bin/env python3
from __future__ import annotations

import csv
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "asic" / "results"
COARSE = (20, 30, 40, 45, 48, 49, 50, 60, 80, 100, 120, 160, 200)


def check(corner: str, period: int) -> dict:
    subprocess.run(["bash", "asic/run_sta.sh", corner, str(period)],
                   cwd=ROOT, capture_output=True, text=True, check=True)
    log = (OUT / f"sta_{corner}_{period}.log").read_text()
    def field(pattern: str) -> str:
        match = re.search(pattern, log, re.MULTILINE)
        if not match:
            raise RuntimeError(f"missing {pattern} in {corner} {period} ns report")
        return match.group(1)
    row = {
        "corner": corner, "period_ns": period,
        "wns_ns": field(r"^wns max ([-\d.]+)$"),
        "tns_ns": field(r"^tns max ([-\d.]+)$"),
        "path_slack_ns": field(r"\s+([-\d.]+)\s+slack \((?:MET|VIOLATED)\)"),
        "startpoint": field(r"^Startpoint: ([^ ]+)"),
        "endpoint": field(r"^Endpoint: ([^ ]+)"),
    }
    print(f"{corner} {period} ns: WNS {row['wns_ns']} ns", flush=True)
    return row


def main() -> None:
    rows = []
    for corner in ("tt", "ss"):
        checked = {period: check(corner, period) for period in COARSE}
        passing = [period for period, row in checked.items()
                   if float(row["wns_ns"]) >= 0]
        failing = [period for period, row in checked.items()
                   if float(row["wns_ns"]) < 0]
        if not passing or not failing:
            raise RuntimeError(f"sweep range did not bracket timing at {corner}")
        high = min(passing)
        low = max(period for period in failing if period < high)
        while high - low > 1:
            period = (high + low) // 2
            row = check(corner, period)
            checked[period] = row
            if float(row["wns_ns"]) >= 0:
                high = period
            else:
                low = period
        rows.extend(checked[period] for period in sorted(checked))
    with (OUT / "timing.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    for corner in ("tt", "ss"):
        best = min(int(row["period_ns"]) for row in rows
                   if row["corner"] == corner and float(row["wns_ns"]) >= 0)
        print(f"{corner} best tested integer period: {best} ns")


if __name__ == "__main__":
    main()
