"""Check Linux package architecture matching with synthetic ELF headers only."""
from pathlib import Path
from struct import pack
from subprocess import run
from tempfile import TemporaryDirectory

gate = Path(__file__).resolve().parents[2] / "linux/pkg/machines.sh"


def elf(cpu, bits=64, endian="<", kind=3):
    wide = bits == 64
    ident = b"\x7fELF" + bytes((2 if wide else 1, 1 if endian == "<" else 2, 1)) + bytes(9)
    body = "HHI" + ("QQQ" if wide else "III") + "IHHHHHH"
    return ident + pack(endian + body, kind, cpu, 1, 0, 0, 0, 0, 64 if wide else 52, 0, 0, 0, 0, 0)


with TemporaryDirectory(prefix="Linux package ") as tmp:
    paths = [Path(tmp) / name for name in ("app", "mcp", "native host", "renderer.so")]

    def check(arch, headers, expected):
        for path, header in zip(paths, headers, strict=True):
            path.write_bytes(header)
        p = run(["sh", gate, arch, *paths], capture_output=True, text=True)
        assert p.returncode == (0 if expected else 1), (arch, p.stderr)
        if not expected:
            assert "Cannot package" in p.stderr or "Invalid ELF header" in p.stderr, p.stderr

    x64, arm, x86 = elf(62), elf(183), elf(3, 32)
    for name, header in (("amd64", x64), ("arm64", arm), ("i386", x86)):
        check(name, [header] * 4, True)
    check("amd64", [elf(62, kind=2), x64, x64, x64], True)
    check("amd64", [arm] * 4, False)
    check("arm64", [x64] * 4, False)
    for index in range(4):
        for wrong in (x86, arm, elf(62, 32), elf(62, endian=">"), b"", b"invalid", x64[:48]):
            files = [x64] * 4
            files[index] = wrong
            check("amd64", files, False)
print("Linux package ELF machine checks passed")
