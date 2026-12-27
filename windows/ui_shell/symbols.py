#!/usr/bin/env python3
"""symbols.py ANDROID_DRAWABLES OUT.otf      linux/ui_shell/symbols.py's font of the screens' symbols, with its glyphs' names kept in the table `post` too.

The toolkit's Windows host looks for `symbols.otf` beside the program and finds "lock.fill" by the name of its glyph; DirectWrite gives the names of a font
of this kind by no other way. Glyph n has the code U+E000 + n - 1. Needs what linux/ui_shell/symbols.py needs."""
import subprocess, sys
from pathlib import Path
from fontTools.ttLib import TTFont
subprocess.run([sys.executable, Path(__file__).parents[2] / "linux/ui_shell/symbols.py", sys.argv[1], sys.argv[2]], check=True)
f = TTFont(sys.argv[2], recalcTimestamp=False); post = f["post"]; post.formatType = 2.0; post.extraNames = []; post.mapping = {}; f.save(sys.argv[2])
f = TTFont(sys.argv[2]); names = f.getGlyphOrder(); codes = f.getBestCmap()
assert f["post"].formatType == 2.0 and all(codes[0xE000 + i] == n for i, n in enumerate(names[1:]))
