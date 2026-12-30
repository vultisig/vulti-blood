"""Compile and inspect watchOS device or simulator objects on Linux. No SDK link."""
import argparse
from typing import NamedTuple
from pathlib import Path
import os
import re
import subprocess


class Profile(NamedTuple):
    blood: str
    sdk: str
    triple: str
    platform: str
    version: str


SIMULATOR = Profile("watchos-sim-arm64", "BLOOD_WATCHOS_SIMULATOR_SDK",
                    "arm64-apple-watchos10.4-simulator", "watchossimulator", "10.4")
DEVICE = Profile("watchos-arm64", "BLOOD_WATCHOS_SDK",
                 "arm64-apple-watchos26.0", "watchos", "26.0")


def run(*args, cwd=None):
    subprocess.run(args, cwd=cwd, check=True)


def build(root, profile):
    here = Path(__file__).resolve().parent
    if root.exists() and any(root.iterdir()):
        raise SystemExit("Use an empty output directory")
    root.mkdir(parents=True, exist_ok=True)
    work = root / "work"
    empty = root / "no-sdk"
    empty.mkdir()
    os.environ.update(BLOOD_OFFLINE="1", BLOOD_TOOLCHAIN_AUTO="0")
    os.environ[profile.sdk] = str(empty)
    os.environ.setdefault("BLOOD_JOBS", "1")
    run("sh", here / "workspace.sh", work)
    run("python3", here / "headless.py", cwd=work)
    run("blood", "--version", cwd=work)
    run("blood", "build", "watch_apple_preview", "--target", profile.blood,
        "--emit", "staticlib,ir", "-o", root / "ir", cwd=work)
    (root / "objects").mkdir()
    for ir in sorted((root / "ir").glob("*.ll")):
        run("clang", "-target", profile.triple, "-c", ir, "-o", root / "objects" / (ir.name + ".o"))


def verify(root, profile):
    shards = sorted((root / "ir").glob("*.ll"))
    objects = sorted((root / "objects").glob("*.o"))
    if not shards or [p.name + ".o" for p in shards] != [p.name for p in objects]:
        raise SystemExit("Expected exactly one object per IR file")
    for ir in shards:
        if re.findall(r'^target triple = "([^"]+)"', ir.read_text(), re.M) != [profile.triple]:
            raise SystemExit(f"Wrong IR target in {ir.name}")
    metadata = subprocess.check_output(["llvm-readobj", "--macho-version-min", *objects], text=True)
    records = re.split(r"^File: ", metadata, flags=re.M)[1:]
    if len(records) != len(objects):
        raise SystemExit("Incomplete Mach-O object list")
    for record in records:
        fields = [line.strip() for line in record.splitlines()]
        for field in ("Format: Mach-O arm64", "Cmd: LC_BUILD_VERSION",
                      f"Platform: {profile.platform}", f"Version: {profile.version}"):
            if fields.count(field) != 1:
                raise SystemExit(f"Missing {field} in {fields[0]}")
    names = subprocess.check_output(["llvm-nm", *objects], text=True)
    for op in ("draw", "tap", "present", "request"):
        name = "_vulti_watch_preview_" + op
        if len(re.findall(r" T " + name + r"$", names, re.M)) != 1:
            raise SystemExit(f"Expected one definition of {name}")
    print(f"{len(objects)} {profile.blood} {profile.version} objects with draw, tap, present and request exports")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--verify-only", action="store_true", help="inspect an existing build")
    parser.add_argument("--device", action="store_true",
                        help="target watchOS 26.0 arm64 LP64 instead of the 10.4 simulator")
    args = parser.parse_args()
    profile = DEVICE if args.device else SIMULATOR
    directory = args.out.resolve()
    if not args.verify_only:
        build(directory, profile)
    verify(directory, profile)
