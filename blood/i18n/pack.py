#!/usr/bin/env python3
"""i18n/words/*.json of vultisig/vulti as one file, words.pack. The translators' files do not change.

  pack.py <words folder> <out> [--store]

"VWP1", u32 blocks, a directory (name [8], u32 at, u32 bytes in the file, u32 bytes unpacked), then the blocks,
each a zlib stream, or as it is where the two sizes are equal (--store: every one). Block "keys": u32 count,
u16 length of each, the keys, sorted by their bytes; a plural form's key is the English, \\x01, the form. A
language's block: u16 length of each value in the keys' order (0: that language has none), the values.
Numbers are little endian."""
import json, struct, sys, zlib
from pathlib import Path


def entries(path):
    out = {}
    for en, v in json.loads(path.read_text(encoding="utf-8")).items():
        pairs = [(f"{en}\x01{form}", t) for form, t in v.items()] if isinstance(v, dict) else [(en, v)]
        assert "\x01" not in en, f"{path.name}: a key holds \\x01"
        for k, t in pairs:
            # An empty value would read as none at all.
            assert isinstance(t, str) and t, f"{path.name}: {en!r} has a value that is empty or no text"
            out[k.encode()] = t.encode()
    return out


# Reader limits in blood/ui_app/core/words.blood (block and packed).
def lengths(items, name, prefix=b""):
    sizes = list(map(len, items))
    if any(n >= 65536 for n in sizes):
        raise ValueError(f"{name}: a text of 64 KiB or more")
    if len(prefix) + 2 * len(items) + sum(sizes) > 4194304:
        raise ValueError(f"{name}: unpacked block exceeds 4 MiB")
    return prefix + struct.pack(f"<{len(items)}H", *sizes) + b"".join(items)


def pack(folder, store=False):
    paths = sorted(Path(folder).glob("*.json"))
    if not paths:
        raise ValueError(f"no *.json in {folder}")
    if 1 + len(paths) > 64:
        raise ValueError("more than 63 languages alongside keys")
    for p in paths:
        if p.stem == "keys" or len(p.stem.encode()) > 8:
            raise ValueError(f"{p.name}: 'keys' is reserved and language names must fit in 8 bytes")
    tables = {p.stem: entries(p) for p in paths}
    keys = sorted(set().union(*tables.values()))
    if len(keys) > 65536:
        raise ValueError("more than 65536 keys including plural forms")
    blocks = [("keys", lengths(keys, "keys", struct.pack("<I", len(keys))))]
    blocks += [(name, lengths([t.get(k, b"") for k in keys], name)) for name, t in tables.items()]
    at = 8 + 20 * len(blocks)
    head, body = b"VWP1" + struct.pack("<I", len(blocks)), b""
    for name, raw in blocks:
        z = raw if store else zlib.compress(raw, 9)
        if len(z) >= len(raw): z = raw
        head += struct.pack("<8sIII", name.encode(), at, len(z), len(raw))
        at += len(z)
        body += z
    return head + body


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--store"]
    if len(args) != 2: sys.exit(__doc__)
    try:
        data = pack(args[0], "--store" in sys.argv)
    except ValueError as error:
        sys.exit(f"pack.py: {error}")
    Path(args[1]).write_bytes(data)
