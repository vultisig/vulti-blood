"""Compare the x86-64 Linux links from one compile, with LLD --emit-relocs.

Compare every sized .text function retained in the smaller program, except
the one C switch. Require the same instruction bytes and relocation targets.
This is a link check, not evidence that a walk calls every retained function.
"""
from bisect import bisect_left, bisect_right
from collections import Counter
from pathlib import Path
import re
import subprocess
import sys


def readelf(path, option):
    return subprocess.check_output(["readelf", "-W", option, path], text=True).splitlines()


class Locations:
    """LLD section-relative relocations move when driver sections disappear."""

    def __init__(self, path, data):
        self.data = data
        self.entries = {}
        rodata = next(l for l in readelf(path, "-S") if "] .rodata " in l)
        address, offset = re.search(r"\.rodata +PROGBITS +(\w+) +(\w+)", rodata).groups()
        self.bias = int(offset, 16) - int(address, 16)
        with open(str(path) + ".map") as lines:
            for line in lines:
                fields = line.split(maxsplit=4)
                if len(fields) != 5 or ":(" not in fields[4]:
                    continue
                start, _, size, _, origin = fields
                if int(size, 16) and re.search(r":\(\.(text|rodata|data\.rel\.ro)\b", origin):
                    self.entries[int(start, 16)] = int(size, 16), origin.strip()
        self.starts = sorted(self.entries)

    def identify(self, address):
        i = bisect_right(self.starts, address) - 1
        start = self.starts[i]
        size, origin = self.entries[start]
        offset = address - start
        if not 0 <= offset < size:
            raise ValueError(f"unmapped address {address:x}")
        merged = re.fullmatch(r"<internal>:\(\.rodata\.cst(\d+)\)", origin)
        if merged:
            width = int(merged[1])
            base = self.bias + address - offset % width
            return origin, self.data[base:base + width], offset % width
        return origin, offset


def functions(path):
    data = Path(path).read_bytes()
    text = next(l for l in readelf(path, "-S") if "] .text " in l)
    section, address, offset = re.search(r"\[ *(\d+)\] .text +PROGBITS +(\w+) +(\w+)", text).groups()
    bias = int(offset, 16) - int(address, 16)
    locations = None
    relocs = {}
    active = False
    for line in readelf(path, "-r"):
        if line.startswith("Relocation section"):
            active = "'.rela.text'" in line
        if not active or "R_X86_64_" not in line:
            continue
        at, _, kind, value, name, sign, extra = line.split()
        relocs[int(at, 16)] = kind, int(value, 16), name, int(sign + extra, 16)
    places = sorted(relocs)
    if not places:
        raise ValueError("missing .rela.text")
    bodies = Counter()
    switches = 0
    for line in readelf(path, "-s"):
        fields = line.split()
        if len(fields) != 8 or fields[3] != "FUNC" or fields[6] != section:
            continue
        name = fields[7]
        start, size = int(fields[1], 16), int(fields[2], 0)
        if name == "vulti_app_words":
            switches += 1
            continue
        if not size:
            continue
        body = bytearray(data[start + bias:start + bias + size])
        refs = []
        for i in range(bisect_left(places, start), bisect_left(places, start + size)):
            at = places[i]
            kind, value, target, addend = relocs[at]
            pos = at - start
            if kind == "R_X86_64_GOTTPOFF":
                # Local-exec TLS offsets must agree byte for byte.
                refs.append((pos, kind, target, addend))
                continue
            if kind not in {"R_X86_64_PC32", "R_X86_64_PLT32", "R_X86_64_GOTPCREL",
                            "R_X86_64_REX_GOTPCRELX", "R_X86_64_GOTPCRELX"} or pos + 4 > size:
                raise ValueError(f"{name}: unsupported relocation {kind}")
            dest = at + int.from_bytes(body[pos:pos+4], "little", signed=True) - addend
            if value and kind in {"R_X86_64_PC32", "R_X86_64_PLT32"} and dest != value:
                raise ValueError(f"{name}: unexpected destination for {target}")
            if target in {".text", ".rodata", ".data.rel.ro"} or target.startswith(".LCPI"):
                if locations is None:
                    locations = Locations(path, data)
                if target.startswith(".LCPI"):
                    target = locations.identify(value)
                else:
                    target = locations.identify(value + addend + 4)
                    addend = -4
            refs.append((pos, kind, target, addend))
            body[pos:pos+4] = bytes(4)
        bodies[name, bytes(body), tuple(refs)] += 1
    if switches != 1:
        raise ValueError("expected one vulti_app_words definition")
    return bodies


def compare(ship, driver):
    a, b = functions(ship), functions(driver)
    for path, bodies, wanted in ((ship, a, False), (driver, b, True)):
        names = {key[0] for key in bodies}
        if "main" not in names or ("vulti_app_driver" in names) != wanted:
            raise ValueError(f"{path}: wrong entry points")
        if not wanted and b"walk FOLDER SCRIPT" in Path(path).read_bytes():
            raise ValueError("walk help in the program without the driver")
    # The program that ships has these besides (mac/ui-shell/no_dumps_apple.c): no crash file. The tests' one keeps its crash files.
    bad = Counter({k: n for k, n in (a - b).items() if not k[0].startswith("vulti_no_dumps")})
    print(f"{sum(a.values())} functions without driver, {sum(b.values())} with driver, {sum(bad.values())} differ")
    if bad:
        raise ValueError("changed or missing: " + ", ".join(key[0] for key in list(bad)[:5]))


if __name__ == "__main__":
    compare(*sys.argv[1:])
