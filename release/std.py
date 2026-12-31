#!/usr/bin/env python3
"""release/std.py STORE     which std a Blood std store was built from, as 64 hexadecimal digits; the same on every host.

A store's own name (the folder under STORE/k2-std) follows the compiler's binary as well as the std: a Mac's compiler gives another name than Linux's
for one and the same std. The store's manifest (STORE/sysroot.k2) also holds `source_tree`, the digest of every source file of std/ and its path, and
nothing of the compiler (compiler/drive/std_sysroot: model.blood, K2StdManifest; local_std.blood, std_source_tree_digest). That is what is printed.
release/pins: BLOOD_STD_SOURCES. The manifest's own seal is not checked here (the compiler checks it whenever it opens the store).
"""
import pathlib, sys

VERSION = 6     # K2_MANIFEST_VERSION: another one may be laid out in another way, so it is refused, not guessed at


def sources(raw):
    size = int.from_bytes(raw[:8], "little"); body = raw[8:-32]
    if size != len(body) or body[0] != VERSION: raise ValueError("not a manifest of version %d" % VERSION)
    # Read from the end: source_tree, form_version u8, wal_format, then nothing (0) or 1, the target's name and three digests of four numbers each.
    # A number is LEB128: its last byte alone is under 128, so it can be read backwards.
    at = len(body)

    def number():
        nonlocal at
        end = at; at -= 1
        if body[at] > 127: raise ValueError("a number does not end")
        while body[at - 1] > 127: at -= 1
        return sum((b & 127) << (7 * i) for i, b in enumerate(body[at:end]))
    # With no development runtime the last byte is 0; with one it is the end of a digest, which is 0 once in 2^57.
    if body[-1] == 0: at -= 1
    else:
        for _ in range(12): number()
        end = at
        while at > 0 and (chr(body[at - 1]).isascii() and (chr(body[at - 1]).isalnum() or body[at - 1] in b"-_.")): at -= 1
        if not end - at or body[at - 1] != end - at or body[at - 2] != 1: raise ValueError("no target's name where it should be")
        at -= 2
    number(); at -= 1     # wal_format, form_version
    four = [number() for _ in range(4)][::-1]
    if not any(four) or max(four) >> 64: raise ValueError("no digest where it should be")
    return "".join("%016x" % n for n in four)


if __name__ == "__main__":
    if len(sys.argv) != 2: sys.exit(__doc__)
    try: print(sources((pathlib.Path(sys.argv[1]) / "sysroot.k2").read_bytes()))
    except (OSError, ValueError, IndexError) as e: sys.exit(f"std.py: {sys.argv[1]}: {e}")
