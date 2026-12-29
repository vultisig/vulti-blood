"""Exercise the Windows installer machine guard on synthetic headers only."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
from struct import pack_into
import sys

script = Path(__file__).resolve().parents[2] / 'windows/pkg/machines.py'


def fixture(cpu, offset=128):
    pe = bytearray(offset + 264)
    pe[:2] = b'MZ'
    pack_into('<I', pe, 60, offset)
    pack_into('<4sH', pe, offset, b'PE\0\0', cpu)
    pack_into('<HHH', pe, offset + 20, 240, 0x22, 0x20B)
    return pe


def check(folder, expected):
    p = run([sys.executable, script, folder], capture_output=True, text=True)
    if expected is None:
        assert p.returncode != 0 and not p.stdout and 'Traceback' not in p.stderr, p
    else:
        assert p.returncode == 0 and p.stdout.strip() == expected, p


with TemporaryDirectory(prefix='Windows build ') as tmp:
    folder = Path(tmp)
    app = folder / 'vulti.exe'
    helpers = [folder / n for n in ('vulti-mcp.exe', 'vulti-native-host.exe')]
    for cpu, other, expected in [(0x8664, 0xAA64, ''), (0xAA64, 0x8664, '-DARM64')]:
        app.write_bytes(fixture(cpu, 8192))
        for h in helpers:
            h.write_bytes(fixture(cpu))
        check(folder, expected)
        for h in helpers:
            h.write_bytes(fixture(other))
            check(folder, None)
            h.write_bytes(fixture(cpu)[:140])
            check(folder, None)
            h.write_bytes(fixture(cpu))
    for field, value in [(60, 0xffffffff), (60, 0), (128, 0), (148, 0), (150, 0x2002), (152, 0x10B)]:
        wrong = fixture(0xAA64)
        pack_into('<I' if field == 60 else '<H', wrong, field, value)
        app.write_bytes(wrong)
        check(folder, None)
    for wrong in [b'', b'MZ', fixture(0x14C), fixture(0x200), fixture(0xAA64)[:-1]]:
        app.write_bytes(wrong)
        check(folder, None)
print('PASS synthetic x64 and ARM64 installer targets')
