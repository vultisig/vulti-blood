#!/usr/bin/env python3
"""release/zip.py FOLDER OUT.zip    FOLDER's files as an archive that is the same bytes whenever it is made: names sorted,
every file with the time SOURCE_DATE_EPOCH, the same mode, nothing of this machine."""
import os, sys, time, zipfile
from pathlib import Path

folder, to = Path(sys.argv[1]), sys.argv[2]
stamp = time.gmtime(max(int(os.environ["SOURCE_DATE_EPOCH"]), 315532800))[:6]
with zipfile.ZipFile(to, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for f in sorted(p for p in folder.rglob("*") if p.is_file() and not p.is_symlink()):
        i = zipfile.ZipInfo(f.relative_to(folder).as_posix(), stamp)
        i.compress_type = zipfile.ZIP_DEFLATED; i.external_attr = 0o100644 << 16; i.create_system = 3
        z.writestr(i, f.read_bytes())
