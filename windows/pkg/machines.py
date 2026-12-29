"""Emit the NSIS architecture selection for the app and packaged Windows helpers."""
import struct
import sys
from pathlib import Path


def machine(path):
    with path.open("rb") as f:
        header = f.read(64)
        if len(header) != 64 or header[:2] != b"MZ":
            raise SystemExit(f"{path.name}: missing DOS header")
        pe = int.from_bytes(header[60:], "little")
        f.seek(pe)
        coff = f.read(24)
        if pe < 64 or len(coff) != 24 or coff[:4] != b"PE\0\0":
            raise SystemExit(f"{path.name}: invalid PE header")
        cpu, size, flags = struct.unpack_from("<H14xHH", coff, 4)
        optional = f.read(size)
    # PE32+ has 112 fixed bytes before the data directories. The
    # characteristics must describe an executable application, not a DLL.
    if (size < 112 or len(optional) != size or optional[:2] != b"\x0b\x02"
            or not flags & 0x0002 or flags & 0x2000):
        raise SystemExit(f"{path.name}: expected a PE32+ executable")
    if cpu not in (0x8664, 0xAA64):
        raise SystemExit(f"{path.name}: unsupported Windows machine {cpu:#x}")
    return cpu


folder = Path(sys.argv[1])
cpu = machine(folder / "vulti.exe")
for helper in ("vulti-mcp.exe", "vulti-native-host.exe"):
    if machine(folder / helper) != cpu:
        raise SystemExit(f"{helper} does not match the target of vulti.exe")
print("-DARM64" if cpu == 0xAA64 else "")
