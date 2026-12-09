#!/usr/bin/env python3
"""Measure four engine configurations on the same binary input stream."""

import argparse
import json
import re
import resource
import shlex
import subprocess
import time
from pathlib import Path


def commands_for(rows: int) -> dict:
    return {
        "Catala native OCaml": ["./native", str(rows)],
        "Verilator (--threads 1)": ["./obj_tax/Vcatala_CalculRevenuQuotiente", str(rows)],
        "Verilator (--threads 8)": ["./obj_tax_t8/Vcatala_CalculRevenuQuotiente", str(rows)],
        "Icarus Verilog": ["vvp", "benchmark.vvp", f"+rows={rows}"],
    }


def run(root: Path, rows: int) -> dict:
    # Fill the OS page cache before measuring any runner.
    with (root / "cases.bin").open("rb") as dataset:
        while dataset.read(1 << 20):
            pass
    # Exclude first-launch overhead consistently for all four executables.
    for command in commands_for(min(rows, 1000)).values():
        subprocess.run(command, cwd=root / "build", capture_output=True, check=True)

    results = {}
    for name, command in commands_for(rows).items():
        print(f"$ {shlex.join(command)}", flush=True)
        start_cpu = resource.getrusage(resource.RUSAGE_CHILDREN)
        start_wall = time.perf_counter()
        process = subprocess.run(command, cwd=root / "build", capture_output=True, text=True)
        seconds = time.perf_counter() - start_wall
        end_cpu = resource.getrusage(resource.RUSAGE_CHILDREN)
        if process.stdout:
            print(process.stdout.strip(), flush=True)
        if process.stderr:
            print(process.stderr.strip(), flush=True)
        process.check_returncode()
        match = re.search(r"^rows=(\d+) checksum=([0-9a-f]+)$", process.stdout, re.M)
        if not match or int(match[1]) != rows:
            raise SystemExit(f"Unexpected result from {name}")
        user = end_cpu.ru_utime - start_cpu.ru_utime
        system = end_cpu.ru_stime - start_cpu.ru_stime
        results[name] = {
            "rows": rows, "checksum": match[2], "wall_seconds": seconds,
            "user_seconds": user, "system_seconds": system,
        }
        print(f"wall={seconds:.6f}s user={user:.6f}s sys={system:.6f}s "
              f"rows/s={rows / seconds:,.0f}\n", flush=True)
    if len({result["checksum"] for result in results.values()}) != 1:
        raise SystemExit("Result checksums differ")
    print("All four checksums match.", flush=True)
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rows", type=int, default=10_000_000)
    parser.add_argument("--json", type=Path, help="Save measurements as JSON")
    args = parser.parse_args()
    if not 1 <= args.rows <= 10_000_000:
        parser.error("--rows must be between 1 and 10000000")
    results = run(Path(__file__).resolve().parent.parent, args.rows)
    if args.json:
        args.json.write_text(json.dumps(results, indent=2) + "\n")
