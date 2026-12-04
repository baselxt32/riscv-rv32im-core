#!/usr/bin/env python3
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
BUILD = ROOT / "build" / "sva"
PROPS = re.findall(r"^\s*(a_\w+): assert property", (HERE / "core_props.sv").read_text(), re.M)


def tool_env():
    env = os.environ.copy()
    script = Path.home() / "oss-cad-suite" / "environment"
    if script.is_file():
        out = subprocess.check_output(
            ["bash", "-c", 'source "$1" >/dev/null && env -0', "bash", str(script)]
        )
        for item in out.split(b"\0"):
            if b"=" in item:
                key, value = item.split(b"=", 1)
                env[os.fsdecode(key)] = os.fsdecode(value)
    if not shutil.which("sby", path=env.get("PATH")):
        raise SystemExit("sby is missing")
    return env


def job_text(prop):
    head, files = (HERE / "core.sby").read_text().split("[files]\n", 1)
    head = head.replace(
        "chformal -early",
        f"chformal -assert -remove t:$check c:core.core_props_i.{prop} %d\nchformal -early",
    )
    paths = [str(ROOT / line) for line in files.splitlines() if line]
    return head + "[files]\n" + "\n".join(paths) + "\n"


def prove(prop, env):
    job = BUILD / f"{prop}.sby"
    job.write_text(job_text(prop))
    log = BUILD / f"{prop}.log"
    start = time.monotonic_ns()
    with log.open("w") as output:
        try:
            process = subprocess.run(
                ["sby", "-f", "-d", str(BUILD / prop), str(job), "prove"],
                cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT,
                timeout=90,
            )
            status = {0: "PROVEN", 2: "FAIL", 4: "UNKNOWN"}.get(process.returncode, "ERROR")
        except subprocess.TimeoutExpired:
            status = "TIMEOUT"
    result = {"property": prop, "status": status,
              "elapsed_ns": time.monotonic_ns() - start,
              "log": str(log.relative_to(ROOT))}
    return result


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    env = tool_env()
    results = []
    with ThreadPoolExecutor(max_workers=2) as pool:
        jobs = [pool.submit(prove, prop, env) for prop in PROPS]
        for job in as_completed(jobs):
            result = job.result()
            results.append(result)
            print(f"{result['property']}: {result['status']}", flush=True)
    results.sort(key=lambda row: PROPS.index(row["property"]))
    (HERE / "results.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()
