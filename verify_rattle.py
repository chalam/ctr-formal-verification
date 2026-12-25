#!/usr/bin/env python3
"""Check the Rattle CTR crate and its three deliberate faults.

PASS for `correct` means `bazel build //ctr:ctr` exits 0. Rattle checks every proof during the build.
PASS for a fault means the build exits nonzero and its output names an open proof goal. A nonzero exit
without a goal is reported as INCONCLUSIVE, since the variant may only have broken the build.

The goal pattern below is an assumption about Rattle's output and should be confirmed on the first run.
Needs Linux x86-64, Bazel 9.3.1 and a bootstrapped Rattle clone at .tools/rattle (see rattle-ctr/README.md).
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODULE = ROOT / "rattle-ctr"
CRATE = MODULE / "ctr"
FAULTS_DIR = MODULE / "faults"
LOGS = ROOT / ".tools"

# Each fault is one exact replacement in src/lib.rt, matching the deliberate errors in README.md.
FAULTS: dict[str, tuple[str, str]] = {
    # R3: include equality, so exactly $10,000 flags.
    "inclusive": ("flagged = flagged || total > LIMIT;", "flagged = flagged || total >= LIMIT;"),
    # R2: check each posting on its own instead of the running total.
    "single": ("flagged = flagged || total > LIMIT;", "flagged = flagged || e.4 > LIMIT;"),
    # R1: split by branch, so only branch 0 (East) counts.
    "branch": ("e.2 == direction {", "e.2 == direction && e.3 == 0 {"),
}

GOAL_PATTERN = re.compile(r"\bgoal\b", re.IGNORECASE)


def bazel(target: str, log: Path) -> tuple[int, str]:
    result = subprocess.run(
        ["bazel", "build", target], cwd=MODULE, capture_output=True, text=True, check=False
    )
    output = result.stdout + result.stderr
    log.write_text(output, encoding="utf-8")
    return result.returncode, output


def make_fault(name: str, old: str, new: str) -> str:
    """Copy the crate under faults/NAME, rename the crate and apply one replacement."""
    crate = f"ctr_{name}"
    target = FAULTS_DIR / name
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(CRATE, target)
    source = target / "src" / "lib.rt"
    text = source.read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit(f"fault {name}: expected exactly one match for {old!r} in src/lib.rt")
    source.write_text(text.replace(old, new), encoding="utf-8")
    for path in target.rglob("*"):
        if path.is_file() and path.suffix in {".antt", ".bazel"}:
            body = path.read_text(encoding="utf-8")
            body = body.replace("Rattle.ctr.", f"Rattle.{crate}.").replace('name = "ctr"', f'name = "{crate}"')
            path.write_text(body, encoding="utf-8")
    return f"//faults/{name}:{crate}"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--only", choices=["correct", *FAULTS], help="run one case")
    args = parser.parse_args()

    if shutil.which("bazel") is None:
        print("bazel not found on PATH", file=sys.stderr)
        return 2
    if not (ROOT / ".tools" / "rattle" / "rattle" / "build" / "rattle").exists():
        print("No bootstrapped compiler at .tools/rattle/rattle/build/rattle", file=sys.stderr)
        return 2
    LOGS.mkdir(exist_ok=True)

    failures = 0
    cases = [args.only] if args.only else ["correct", *FAULTS]
    for case in cases:
        log = LOGS / f"rattle-{case}.log"
        if case == "correct":
            status, _ = bazel("//ctr:ctr", log)
            verdict = "PASS" if status == 0 else "FAIL"
        else:
            status, output = bazel(make_fault(case, *FAULTS[case]), log)
            if status == 0:
                verdict = "FAIL"  # The contract did not catch the fault, so it is too weak.
            elif GOAL_PATTERN.search(output):
                verdict = "PASS"
            else:
                verdict = "INCONCLUSIVE"
        print(f"{verdict} rattle {case} ({log.relative_to(ROOT)})")
        failures += verdict != "PASS"
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
