#!/usr/bin/env python3
"""Inspect an unsigned Android Blood shared library on Linux: arm64, or with --x86-64 as the last word that one."""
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


def version_owners(path):
    """GNU readelf uses a local version index to disambiguate e.g. LIBC."""
    owners = {}
    owner = None
    for row in inspect(path, "--version-info").splitlines():
        if found := re.search(r"\bFile: (\S+)\s+Cnt:", row):
            owner = found[1]
        elif found := re.search(r"\bName: (\S+)\s+Flags: .*?\s+Version: (\d+)", row):
            check(owner and found[2] not in owners, "invalid version owner")
            owners[found[2]] = (owner, found[1])
    return owners


def symbols(path, owners=None, *, host=False):
    exported, required = set(), set()
    for row in inspect(path, "--dyn-syms").splitlines():
        columns = row.split()
        if len(columns) < 8 or not columns[0].endswith(":") or not columns[0][:-1].isdigit():
            continue
        symbol = columns[7]
        if columns[6] == "UND":
            if owners is None or columns[4] == "WEAK":
                continue
            owner = ""
            if "@" in symbol:
                index = columns[8].strip("()") if len(columns) > 8 else ""
                owner, version = owners.get(index, ("", ""))
                check(owner and symbol.endswith("@" + version), f"missing version owner for {symbol}")
            required.add((owner, symbol))
        elif columns[4] in ("GLOBAL", "WEAK") and columns[5] in ("DEFAULT", "PROTECTED"):
            if host and columns[3:5] != ["FUNC", "GLOBAL"]:
                continue
            # An @@ default export can also satisfy an unversioned import.
            exported.add(symbol.replace("@@", "@"))
            if "@@" in symbol:
                exported.add(symbol.split("@@")[0])
    return exported, required


def run(lib, api, entry="JNI_OnLoad", x64=False):
    header = inspect(lib, "-h")
    check(("X86-64" if x64 else "AArch64") in header and "ELF64" in header and "DYN " in header, f"expected Android {'x86-64' if x64 else 'arm64'} ELF library")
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
    exported, required = symbols(lib, version_owners(lib), host=True)
    check(entry in exported, f"missing host entry {entry}")
    callbacks = {"blood_android_" + name for name in ("open", "event", "snapshot", "close")}
    if lib.name == "libwatch_preview.so":
        # The reader is weakly linked in the generic host but required for TalkBack here.
        callbacks.add("blood_android_reader")
    else:
        callbacks.add("vulti_phone_call")
    check(callbacks <= exported, f"Missing {lib.name} callbacks: {sorted(callbacks - exported)}")
    sysroot = (Path(os.environ["ANDROID_NDK_HOME"]) / "toolchains/llvm/prebuilt/linux-x86_64"
               / "sysroot/usr/lib" / ("x86_64-linux-android" if x64 else "aarch64-linux-android") / str(api))
    available = set()
    for name in needed:
        check(name in {"libc.so", "libdl.so", "libm.so", "libandroid.so", "liblog.so"},
              f"unexpected dependency {name}, review before shipping")
        for symbol in symbols(sysroot / name)[0]:
            available.add((name if "@" in symbol else "", symbol))
    check(required <= available, f"unresolved symbols against NDK API {api}: {sorted(required-available)}")
    versioned = sum(bool(owner) for owner, _ in required)
    print(f"{entry} exported, {len(required)} strong imports present in API {api} stubs, {versioned} versioned")
    raw = zlib.compressobj(level=9, wbits=-15)
    size = 0
    with lib.open("rb") as stream:
        for data in iter(lambda: stream.read(1 << 20), b""):
            size += len(raw.compress(data))
    print(f"Raw deflate 9, library only: {size + len(raw.flush()):,} bytes")


if __name__ == "__main__":
    x64 = sys.argv[-1] == "--x86-64"
    if x64:
        sys.argv.pop()
    if len(sys.argv) != 2 or Path(sys.argv[1]).name not in ("libapp.so", "libwatch_preview.so"):
        raise SystemExit(f"usage: {sys.argv[0]} path/to/libapp.so | path/to/libwatch_preview.so [--x86-64]")
    path = Path(sys.argv[1])
    run(path, 31 if path.name == "libapp.so" else 28, x64=x64)
