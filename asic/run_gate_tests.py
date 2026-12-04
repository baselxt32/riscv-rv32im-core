#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "verify"))
from official import IMEM_BYTES, TESTS, get_tests, load_elf
from tool_env import load_oss_cad


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run-tag", default="baseline_50")
    parser.add_argument("--netlist", type=Path)
    parser.add_argument("--test")
    args = parser.parse_args()

    run_dir = ROOT / "asic" / "runs" / args.run_tag
    netlist = args.netlist or run_dir / "final" / "nl" / "core_top.nl.v"
    if not netlist.is_file():
        raise SystemExit(f"netlist not found: {netlist}")
    config = json.loads((run_dir / "resolved.json").read_text())
    models = config["CELL_VERILOG_MODELS"]
    load_oss_cad()
    verilator = shutil.which("verilator")
    if not verilator:
        raise SystemExit("Verilator is required")

    build = ROOT / "asic" / "build" / "gate"
    build.mkdir(parents=True, exist_ok=True)
    exe = build / "Vgate_official_tb"
    command = [
        verilator, "--binary", "--timing", "-Wno-fatal", "-j", "4",
        "--top-module", "gate_official_tb", "--Mdir", str(build),
        *models, str(netlist),
        str(ROOT / "rtl" / "imem.sv"),
        str(ROOT / "rtl" / "dmem.sv"),
        str(ROOT / "asic" / "gate_official_tb.sv"),
    ]
    compile_result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
    (build / "compile.log").write_text(compile_result.stdout + compile_result.stderr)
    if compile_result.returncode:
        raise SystemExit(f"gate compile failed: {build / 'compile.log'}")

    get_tests()
    names = sorted(path.name for path in TESTS.iterdir() if path.is_file())
    if args.test:
        names = [name for name in names if name == args.test]
    if not names:
        raise SystemExit("no matching official tests")

    results = []
    for name in names:
        if name == "rv32ui-p-fence_i":
            results.append({"test": name, "status": "SKIP", "reason": "Zifencei is outside RV32IM"})
            continue
        imem, dmem, tohost = load_elf(TESTS / name)
        imem_path = build / "imem.hex"
        dmem_path = build / "dmem.hex"
        imem_path.write_text("".join(
            f"{struct.unpack_from('<I', imem, pos)[0]:08x}\n"
            for pos in range(0, IMEM_BYTES, 4)))
        dmem_path.write_text("".join(f"{byte:02x}\n" for byte in dmem))
        sim = subprocess.run(
            [str(exe), f"+imem={imem_path}", f"+dmem={dmem_path}",
             f"+tohost={tohost:08x}"],
            cwd=ROOT, text=True, capture_output=True, timeout=120)
        passed = sim.returncode == 0 and "OFFICIAL PASS" in sim.stdout
        lines = (sim.stdout + sim.stderr).strip().splitlines()
        detail = next((line for line in lines if "OFFICIAL PASS" in line),
                      lines[-1] if lines else "no simulator output")
        results.append({"test": name, "status": "PASS" if passed else "FAIL",
                        "detail": detail})
        print(f"{results[-1]['status']} {name}: {results[-1]['detail']}", flush=True)
    output = ROOT / "asic" / "results" / "gate_official_results.json"
    output.write_text(json.dumps(results, indent=2) + "\n")
    passed = sum(row["status"] == "PASS" for row in results)
    failed = sum(row["status"] == "FAIL" for row in results)
    skipped = sum(row["status"] == "SKIP" for row in results)
    print(f"Gate official tests: {passed} pass, {failed} fail, {skipped} skip")
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
