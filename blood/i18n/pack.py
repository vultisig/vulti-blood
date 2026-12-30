#!/usr/bin/env python3
"""i18n/words/*.json of vultisig/vulti as one file, words.pack. The translators' files do not change.
What the released app does not say, own/<language>.json beside this file has; where both have a text, the translators' stands.

  pack.py <words folder> <out> [--store]
  pack.py --check <staged resources folder>

"VWP1", u32 blocks, a directory (name [8], u32 at, u32 bytes in the file, u32 bytes unpacked), then the blocks,
each a zlib stream, or as it is where the two sizes are equal (--store: every one). Block "keys": u32 count,
u16 length of each, the keys, sorted by their bytes; a plural form's key is the English, \\x01, the form. A
language's block: u16 length of each value in the keys' order (0: that language has none), the values.
Numbers are little endian."""
import json, struct, sys, zlib
from pathlib import Path


# Reader limits in blood/ui_app/core/words.blood (block and packed).
MAX_BLOCKS = 64
MAX_BLOCK_BYTES = 4194304
MAX_KEYS = 65536
OWN = Path(__file__).resolve().parent / "own"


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


def lengths(items, name, prefix=b""):
    sizes = list(map(len, items))
    if any(n >= 65536 for n in sizes):
        raise ValueError(f"{name}: a text of 64 KiB or more")
    if len(prefix) + 2 * len(items) + sum(sizes) > MAX_BLOCK_BYTES:
        raise ValueError(f"{name}: unpacked block exceeds 4 MiB")
    return prefix + struct.pack(f"<{len(items)}H", *sizes) + b"".join(items)


def pack(folder, store=False):
    paths = sorted(Path(folder).glob("*.json"))
    if not paths:
        raise ValueError(f"no *.json in {folder}")
    if 1 + len(paths) > MAX_BLOCKS:
        raise ValueError("more than 63 languages alongside keys")
    for p in paths:
        if p.stem == "keys" or len(p.stem.encode()) > 8:
            raise ValueError(f"{p.name}: 'keys' is reserved and language names must fit in 8 bytes")
    tables = {p.stem: entries(p) for p in paths}
    for name, t in tables.items():
        own = OWN / f"{name}.json"
        if own.is_file(): tables[name] = entries(own) | t
    keys = sorted(set().union(*tables.values()))
    if len(keys) > MAX_KEYS:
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


def unpack_block(f, location):
    offset, size, raw = location
    if size > raw or raw > MAX_BLOCK_BYTES:
        raise ValueError("invalid words.pack block size")
    f.seek(offset)
    data = f.read(size)
    if size < raw:
        z = zlib.decompressobj()
        data = z.decompress(data, raw + 1)
        if not z.eof:
            raise ValueError("invalid words.pack stream")
    if len(data) != raw:
        raise ValueError("truncated words.pack block")
    return data


def check_pack(f):
    """Check a prebuilt pack one block at a time against the Blood reader."""
    magic, count = struct.unpack("<4sI", f.read(8))
    if magic != b"VWP1" or not 2 <= count <= MAX_BLOCKS:
        raise ValueError("invalid words.pack header")
    end = f.seek(0, 2)
    f.seek(8)
    directory = {}
    for _ in range(count):
        name, at, size, raw = struct.unpack("<8sIII", f.read(20))
        name = name.rstrip(b"\0")
        if not name or name in directory or at + size > end:
            raise ValueError("invalid words.pack directory")
        directory[name] = (at, size, raw)
    if b"keys" not in directory:
        raise ValueError("missing words.pack keys")
    keys = directory.pop(b"keys")
    for i, location in enumerate([keys, *directory.values()]):
        data = unpack_block(f, location)
        if i == 0:
            n, = struct.unpack_from("<I", data)
            if n > MAX_KEYS:
                raise ValueError("too many words.pack keys")
        start = 4 if i == 0 else 0
        pos = start + 2 * n
        for length in struct.unpack_from(f"<{n}H", data, start):
            data[pos:pos + length].decode("utf-8")
            pos += length
        if pos != len(data):
            raise ValueError("invalid words.pack text lengths")


def check(folder):
    """The app reads JSON first and falls back to a pack or built-in English."""
    folder = Path(folder)
    if not (folder / "words").is_dir():
        raise ValueError("missing words directory")
    for path in (folder / "words").glob("*.json"):
        if not isinstance(json.loads(path.read_text(encoding="utf-8")), dict):
            raise ValueError(f"{path.name}: expected a JSON object")
    path = folder / "words.pack"
    if path.exists() or path.is_symlink():
        try:
            with path.open("rb") as f:
                check_pack(f)
        except (struct.error, zlib.error) as error:
            raise ValueError(f"invalid words.pack: {error}") from error


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--check":
        try:
            check(sys.argv[2])
        except (ValueError, OSError) as error:
            sys.exit(f"pack.py: {error}")
        sys.exit(0)
    args = [a for a in sys.argv[1:] if a != "--store"]
    if len(args) != 2: sys.exit(__doc__)
    try:
        data = pack(args[0], "--store" in sys.argv)
    except ValueError as error:
        sys.exit(f"pack.py: {error}")
    Path(args[1]).write_bytes(data)
