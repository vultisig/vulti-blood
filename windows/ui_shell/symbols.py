#!/usr/bin/env python3
"""symbols.py ANDROID_DRAWABLES OUT.otf      linux/ui_shell/symbols.py's font of the screens' symbols, with its glyphs' names kept in the table `post` too.

The toolkit's Windows host looks for `symbols.otf` beside the program and finds "lock.fill" by the name of its glyph; DirectWrite gives the names of a font
of this kind by no other way. Glyph n has the code U+E000 + n - 1. Needs what linux/ui_shell/symbols.py needs."""
import struct, subprocess, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables.DefaultTable import DefaultTable
subprocess.run([sys.executable, Path(__file__).parents[2] / "linux/ui_shell/symbols.py", sys.argv[1], sys.argv[2]], check=True)
f = TTFont(sys.argv[2], recalcTimestamp=False)
# The Windows reader looks up the custom strings in post 2.0. A normal
# fontTools save substitutes Macintosh indices for plus, minus and ellipsis,
# leaving those symbols unnamed in the host. Store every symbol explicitly.
names = f.getGlyphOrder()
assert names[0] == ".notdef"
post = DefaultTable("post")
post.data = struct.pack(">I", 0x00020000) + f.reader["post"][4:32]
post.data += struct.pack(">HH", len(names), 0)  # glyph count and .notdef
post.data += b"".join(struct.pack(">H", 258 + i) for i in range(len(names) - 1))
post.data += b"".join(bytes([len(n)]) + n.encode("ascii") for n in names[1:])
f["post"] = post
f.save(sys.argv[2])
f = TTFont(sys.argv[2])
codes = f.getBestCmap()
assert f.reader["post"] == post.data and f["post"].formatType == 2.0
assert f.getGlyphOrder() == names and all(codes[0xE000 + i] == n for i, n in enumerate(names[1:]))
