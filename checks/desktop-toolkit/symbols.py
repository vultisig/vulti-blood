"""Exercise both desktop package checks with locally generated symbol fonts."""
from pathlib import Path
import subprocess
import sys
import tempfile

from fontTools.ttLib import TTFont

root = Path(__file__).resolve().parents[2]
source = root / "android/ui_shell/res/drawable"
linux = root / "linux/ui_shell/symbols.py"
windows = root / "windows/ui_shell/symbols.py"


def run(script, *args, error=None):
    result = subprocess.run([sys.executable, "-B", script, *args], capture_output=True, text=True)
    if error is None:
        if result.returncode:
            raise RuntimeError(result.stderr)
    elif not result.returncode or error not in result.stderr:
        raise RuntimeError(f"expected {error}, got {result.returncode}: {result.stderr}")


with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    native = tmp / "linux.otf"
    explicit = tmp / "windows.otf"
    run(linux, source, native)
    run(windows, source, explicit)
    run(linux, source, native, "--check", "linux")
    for host in ("linux", "windows"):
        run(linux, source, explicit, "--check", host)
        for data in (b"", b"OTTO", explicit.read_bytes()[:512]):
            invalid = tmp / "invalid.otf"
            invalid.write_bytes(data)
            run(linux, source, invalid, "--check", host, error=f"invalid {host} symbols.otf")

    run(linux, source, native, "--check", "windows", error="post 2.0")
    with TTFont(explicit, recalcTimestamp=False) as font:
        # A default fontTools save substitutes Macintosh indices for plus and minus.
        assert font["post"].formatType == 2.0
        font.save(tmp / "implicit.otf")
    run(linux, source, tmp / "implicit.otf", "--check", "windows", error="Windows cannot resolve")

    # Simulate a new catalog entry without touching any tracked drawable.
    (tmp / "symbol_new_choice.xml").touch()
    for host in ("linux", "windows"):
        run(linux, tmp, explicit, "--check", host, error="missing new.choice")
    print("Desktop symbol checks passed")
