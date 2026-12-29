"""Compile and inspect watchOS simulator objects on Linux. No SDK link."""
import argparse
from pathlib import Path
import os
import re
import subprocess


TARGET = "arm64-apple-watchos10.4-simulator"


def run(*args, cwd=None):
    subprocess.run(args, cwd=cwd, check=True)


def build(root):
    here = Path(__file__).resolve().parent
    if root.exists() and any(root.iterdir()):
        raise SystemExit("Use an empty output directory")
    root.mkdir(parents=True, exist_ok=True)
    work = root / "work"
    empty = root / "no-sdk"
    empty.mkdir()
    os.environ.update(BLOOD_OFFLINE="1", BLOOD_TOOLCHAIN_AUTO="0",
                      BLOOD_WATCHOS_SIMULATOR_SDK=str(empty))
    os.environ.setdefault("BLOOD_JOBS", "1")
    run("sh", here / "workspace.sh", work)
    run("python3", here / "headless.py", cwd=work)
    run("blood", "--version", cwd=work)
    run("blood", "build", "watch_apple_preview", "--target", "watchos-sim-arm64",
        "--emit", "staticlib,ir", "-o", root / "ir", cwd=work)
    (root / "objects").mkdir()
    for ir in sorted((root / "ir").glob("*.ll")):
        run("clang", "-target", TARGET, "-c", ir, "-o", root / "objects" / (ir.name + ".o"))


def verify(root):
    shards = sorted((root / "ir").glob("*.ll"))
    objects = sorted((root / "objects").glob("*.o"))
    if not shards or [p.name + ".o" for p in shards] != [p.name for p in objects]:
        raise SystemExit("Expected exactly one object per IR file")
    for ir in shards:
        if re.findall(r'^target triple = "([^"]+)"', ir.read_text(), re.M) != [TARGET]:
            raise SystemExit(f"Wrong IR target in {ir.name}")
    metadata = subprocess.check_output(["llvm-readobj", "--macho-version-min", *objects], text=True)
    records = re.split(r"^File: ", metadata, flags=re.M)[1:]
    if len(records) != len(objects):
        raise SystemExit("Incomplete Mach-O object list")
    for record in records:
        fields = [line.strip() for line in record.splitlines()]
        for field in ("Format: Mach-O arm64", "Cmd: LC_BUILD_VERSION",
                      "Platform: watchossimulator", "Version: 10.4"):
            if fields.count(field) != 1:
                raise SystemExit(f"Missing {field} in {fields[0]}")
    names = subprocess.check_output(["llvm-nm", *objects], text=True)
    for op in ("draw", "tap", "present", "request"):
        name = "_vulti_watch_preview_" + op
        if len(re.findall(r" T " + name + r"$", names, re.M)) != 1:
            raise SystemExit(f"Expected one definition of {name}")
    print(f"{len(objects)} arm64 watchOS 10.4 simulator objects with draw, tap, present and request exports")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--verify-only", action="store_true", help="inspect an existing build")
    args = parser.parse_args()
    directory = args.out.resolve()
    if not args.verify_only:
        build(directory)
    verify(directory)
