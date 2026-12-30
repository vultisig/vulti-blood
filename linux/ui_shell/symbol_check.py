"""Build-time check of the staged CFF symbol font, using the generator's fontTools."""
import struct

from fontTools.ttLib import TTFont


def windows_names(font, cmap):
    # text_win.c reads only explicit post 2.0 strings. fontTools alone also
    # resolves Macintosh indices, hiding missing plus, minus and ellipsis.
    post = font.reader["post"]
    if post[:4] != b"\0\2\0\0":
        raise ValueError("Windows needs a post 2.0 symbol font")
    count = struct.unpack_from(">H", post, 32)[0]
    indices = struct.unpack_from(f">{count}H", post, 34)
    strings = []
    at = 34 + 2 * count
    while at < len(post) and len(strings) < count:
        end = at + 1 + post[at]
        if end > len(post):
            raise ValueError("truncated post name")
        strings.append(post[at + 1:end].decode("ascii"))
        at = end
    for code, name in cmap.items():
        index = indices[1 + code - 0xE000] - 258
        if not 0 <= index < len(strings) or strings[index] != name:
            raise ValueError(f"Windows cannot resolve {name}")


def check(path, host, required):
    if host not in ("windows", "linux"):
        raise ValueError("unknown desktop host")
    with TTFont(path, checkChecksums=2) as font:
        # Linux asks FreeType for CFF names in the private area. Windows
        # derives the code point from each glyph's position in post.
        names = font["CFF "].cff.topDictIndex[0].charset
        cmap = {c: n for c, n in font.getBestCmap().items() if 0xE000 <= c <= 0xF8FF}
        if host == "linux" and len(cmap) > 512:
            raise ValueError("too many symbols for the Linux reader")
        if host == "windows":
            windows_names(font, cmap)
        for code, name in cmap.items():
            if names[font.getGlyphID(name)] != name:
                raise ValueError(f"invalid glyph for {name}")
            if host == "linux" and len(name) >= 63:
                raise ValueError("symbol name exceeds the Linux reader limit")
        missing = sorted(required.difference(cmap.values()))
        if missing:
            raise ValueError("missing " + ", ".join(missing))
