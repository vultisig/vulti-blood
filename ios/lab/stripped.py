#!/usr/bin/env python3
"""stripped.py APP.app     refuses an iPhone app whose programs still have the names of their own functions: then ios/link-flags did not reach the link, or
nothing was stripped, and the app is megabytes larger than it has to be. Reads the files itself, on any computer. The watch app in Watch/ is not looked at."""
import struct, sys
from pathlib import Path

MAGIC, SYMTAB, LIBRARY = 0xFEEDFACF, 2, 6
MOST = 64          # what `strip` leaves of a program: its header's name, and what is looked up by name while it runs


def names(b):
    """(names of its own that stay inside, names it gives to others), or None for what is no 64-bit Mach-O. Several processors: all of them."""
    if b[:4] == b"\xca\xfe\xba\xbe":
        parts = [struct.unpack_from(">5I", b, 8 + 20 * i) for i in range(struct.unpack_from(">I", b, 4)[0])]
        found = [names(b[at:at + size]) for _, _, at, size, _ in parts]
        return None if None in found else tuple(map(sum, zip(*found)))
    if len(b) < 32 or struct.unpack_from("<I", b)[0] != MAGIC: return None
    at, inside, given = 32, 0, 0
    for _ in range(struct.unpack_from("<I", b, 16)[0]):
        what, size = struct.unpack_from("<2I", b, at)
        if what == SYMTAB:
            first, n = struct.unpack_from("<2I", b, at + 8)
            for i in range(n):
                kind = b[first + 16 * i + 4]
                if kind & 0xE0: inside += 1                      # a debugger's
                elif kind & 0x0E == 0x0E: inside, given = inside + (not kind & 1), given + (kind & 1)
        at += size
    # A library's given names are what it is for.
    return inside, 0 if struct.unpack_from("<I", b, 12)[0] == LIBRARY else given


def main(app):
    seen = bad = 0
    for f in sorted(app.rglob("*")):
        if f.is_symlink() or not f.is_file() or f.relative_to(app).parts[0] == "Watch": continue
        n = names(f.read_bytes())
        if n is None: continue
        seen += 1
        if sum(n) > MOST: bad += 1; print(f"stripped: NO: {f.relative_to(app)} still has {sum(n)} names of its own (ios/link-flags)")
    if not seen: sys.exit(f"stripped: there is no program in {app}")
    if bad: sys.exit(1)
    print(f"stripped: {seen} programs, none with the names of its functions")


if __name__ == "__main__":
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(Path(sys.argv[1]))
