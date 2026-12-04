#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "verify"))
from regress import i, list_program, matrix_program, s, stride_program
from tool_env import load_oss_cad


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run-tag", default="baseline_50")
    parser.add_argument("--netlist", type=Path)
    args = parser.parse_args()

    run_dir = ROOT / "asic" / "runs" / args.run_tag
    netlist = args.netlist or run_dir / "final" / "nl" / "core_top.nl.v"
    if not netlist.is_file():
        raise SystemExit(f"netlist not found: {netlist}")
    config = json.loads((run_dir / "resolved.json").read_text())
    load_oss_cad()
    verilator = shutil.which("verilator")
    if not verilator:
        raise SystemExit("Verilator is required")

    build = ROOT / "asic" / "build" / "gate_workload"
    build.mkdir(parents=True, exist_ok=True)
    exe = build / "Vgate_workload_tb"
    command = [
        verilator, "--binary", "--timing", "-Wno-fatal", "-j", "4",
        "--top-module", "gate_workload_tb", "--Mdir", str(build),
        *config["CELL_VERILOG_MODELS"], str(netlist),
        str(ROOT / "rtl" / "imem.sv"),
        str(ROOT / "rtl" / "dmem.sv"),
        str(ROOT / "asic" / "gate_workload_tb.sv"),
    ]
    compile_result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
    (build / "compile.log").write_text(compile_result.stdout + compile_result.stderr)
    if compile_result.returncode:
        raise SystemExit(f"gate compile failed: {build / 'compile.log'}")

    cases = {
        "matrix": matrix_program(),
        "stride": stride_program(),
        "list": list_program()[0],
    }
    done = [(1 << 12) | (30 << 7) | 0x37, i(1, 0, 0, 29), s(0, 29, 30, 2)]
    results = []
    for name, words in cases.items():
        path = build / f"{name}.hex"
        path.write_text("".join(f"{word:08x}\n" for word in words + done))
        sim = subprocess.run([str(exe), f"+program={path}", f"+case={name}"],
                             cwd=ROOT, text=True, capture_output=True, timeout=120)
        passed = sim.returncode == 0 and f"WORKLOAD PASS {name}" in sim.stdout
        lines = (sim.stdout + sim.stderr).splitlines()
        detail = next((line for line in lines if f"WORKLOAD PASS {name}" in line),
                      lines[-1] if lines else "no simulator output")
        results.append({"workload": name, "status": "PASS" if passed else "FAIL",
                        "detail": detail})
        print(f"{results[-1]['status']} {name}: {detail}", flush=True)

    output = ROOT / "asic" / "results" / "gate_workload_results.json"
    output.write_text(json.dumps(results, indent=2) + "\n")
    if any(row["status"] == "FAIL" for row in results):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
