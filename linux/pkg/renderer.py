"""Check the packaged renderer's public entry points without loading either file."""
import os
from pathlib import Path
import re
import subprocess
import sys


def readelf(path, section):
    return subprocess.check_output(
        ["readelf", "--wide", section, "--", path],
        env={**os.environ, "LC_ALL": "C"}, text=True, errors="replace",
    )


def symbols(path, imports):
    for line in readelf(path, "--dyn-syms").splitlines():
        fields = line.split()
        if len(fields) < 8 or not fields[7].startswith("wgpu"):
            continue
        kind, binding, visibility, section, name = fields[3:8]
        if imports:
            if section == "UND" and binding == "GLOBAL":
                yield name
        elif (section != "UND" and kind in ("FUNC", "IFUNC")
              and binding in ("GLOBAL", "WEAK") and visibility in ("DEFAULT", "PROTECTED")):
            # A default version also satisfies unversioned callers.
            yield name.replace("@@", "@")
            if "@@" in name:
                yield name.split("@@", 1)[0]


def check(app, renderer):
    required = set(symbols(app, True))
    needed = re.findall(r"\(NEEDED\).*?\[([^]]+)\]", readelf(app, "--dynamic"))
    for library in needed:
        if Path(library).name.startswith("libwgpu_native.so") and library != "libwgpu_native.so":
            raise ValueError(f"app requests {library}, package provides libwgpu_native.so")
    if not required:
        return  # A statically linked renderer has no imports to verify.
    if "libwgpu_native.so" not in needed:
        raise ValueError("app imports wgpu functions without a dependency on libwgpu_native.so")
    missing = sorted(required.difference(symbols(renderer, False)))
    if missing:
        raise ValueError(f"renderer lacks {len(missing)} of {len(required)} required functions, including {missing[0]}")
    print(f"Linux renderer provides all {len(required)} required functions", file=sys.stderr)


if __name__ == "__main__":
    try:
        check(*sys.argv[1:])
    except (OSError, ValueError, subprocess.CalledProcessError) as err:
        sys.exit(f"Cannot package Linux renderer: {err}")
