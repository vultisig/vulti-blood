#!/usr/bin/env python3
"""Inspect an unsigned Android arm64 Blood shared library on Linux."""
import os
import re
import subprocess
import sys
import zlib
from pathlib import Path


def inspect(path, *opts):
    return subprocess.check_output(["readelf", "-W", *opts, str(path)], text=True,
                                   env={**os.environ, "LC_ALL": "C"})


def check(ok, message):
    if not ok:
        raise SystemExit(message)


def symbols(path):
    exported, required = set(), set()
    for row in inspect(path, "--dyn-syms").splitlines():
        columns = row.split()
        if len(columns) < 8 or not columns[0].endswith(":") or not columns[0][:-1].isdigit():
            continue
        symbol = columns[7].split("@")[0]
        if columns[6] == "UND":
            if columns[4] != "WEAK":
                required.add(symbol)
        elif columns[4] in ("GLOBAL", "WEAK") and columns[5] in ("DEFAULT", "PROTECTED"):
            exported.add(symbol)
    return exported, required


def run(lib, api, entry="JNI_OnLoad"):
    header = inspect(lib, "-h")
    check("AArch64" in header and "ELF64" in header and "DYN " in header, "expected Android arm64 ELF library")
    alignment = []
    for row in inspect(lib, "-l").splitlines():
        cols = row.split()
        if cols and cols[0] == "LOAD":
            align = int(cols[-1], 16)
            offset = int(cols[1], 16)
            address = int(cols[2], 16)
            check(align >= 16384 and (address - offset) % 16384 == 0, "LOAD incompatible with 16 KiB pages")
            alignment.append(align)
    check(alignment, "no loadable segments")
    dynamic = inspect(lib, "-d")
    check("(TEXTREL)" not in dynamic, "text relocations are unsupported")
    needed = sorted(re.findall(r"\(NEEDED\).*?\[(.*?)\]", dynamic))
    print(f"{lib.name}: {lib.stat().st_size:,} bytes, LOAD alignment {alignment}")
    print("Direct imports:", ", ".join(needed))
    check(needed, "no system imports found")
    exported, required = symbols(lib)
    check(entry in exported, f"missing host entry {entry}")
    sysroot = (Path(os.environ["ANDROID_NDK_HOME"]) / "toolchains/llvm/prebuilt/linux-x86_64"
               / "sysroot/usr/lib/aarch64-linux-android" / str(api))
    available = set()
    for name in needed:
        check(name in {"libc.so", "libdl.so", "libm.so", "libandroid.so", "liblog.so"},
              f"unexpected dependency {name}, review before shipping")
        available.update(symbols(sysroot / name)[0])
    check(required <= available, f"unresolved symbol names against NDK API {api}: {sorted(required-available)}")
    print(f"{entry} exported, {len(required)} strong import names present in API {api} stubs")
    raw = zlib.compressobj(level=9, wbits=-15)
    size = 0
    with lib.open("rb") as stream:
        for data in iter(lambda: stream.read(1 << 20), b""):
            size += len(raw.compress(data))
    print(f"Raw deflate 9, library only: {size + len(raw.flush()):,} bytes")


if __name__ == "__main__":
    if len(sys.argv) != 2 or Path(sys.argv[1]).name not in ("libapp.so", "libwatch_preview.so"):
        raise SystemExit(f"usage: {sys.argv[0]} path/to/libapp.so | path/to/libwatch_preview.so")
    path = Path(sys.argv[1])
    run(path, 31 if path.name == "libapp.so" else 28)
