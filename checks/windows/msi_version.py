"""msi_version.py      an MSI of each of 26.64, 26.255, 26.256, 26.257 and 27.1, of a stage with nothing in it: what it says of itself, and that each is newer than the one
before, as Windows Installer compares them (three numbers). On Linux, with wixl and msitools; what the list of programs shows is checks/windows/msi.sh's, on a real Windows."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
import os, shutil, sys

pkg = Path(__file__).resolve().parents[2] / "windows/pkg"
sys.path.insert(0, str(pkg))
from msi_version import inside

WANT = {"26.64": "26.64", "26.255": "26.255", "26.256": "26.255.256", "26.257": "26.255.257", "27.1": "27.1"}
env = {k: v for k, v in os.environ.items() if k not in ("VB_KIND", "SOURCE_DATE_EPOCH", "KEEP_WXS")} | {"HOST": "com.example.host"}


def make(version, out, stage):
    return run([sys.executable, str(pkg / "msi.py"), str(stage), str(out), "An Example", "com.example", version, "x64"], env=env, capture_output=True, text=True)


def table(msi, name):
    return [l.split("\t") for l in run(["msiinfo", "export", str(msi), name], capture_output=True, text=True, check=True).stdout.splitlines()[3:]]


with TemporaryDirectory() as t:
    t = Path(t); stage = t / "stage"; stage.mkdir(); shutil.copy(pkg / "vulti.ico", stage / "vulti.ico")
    before, codes = (0, 0, 0), set()
    for v, want in WANT.items():
        r = make(v, t / "a.msi", stage); assert r.returncode == 0, (v, r.stderr)
        has = {k[0]: k[1].strip() for k in table(t / "a.msi", "Property")}
        assert has["ProductVersion"] == want == inside(v), (v, has["ProductVersion"])
        now = tuple(([int(x) for x in want.split(".")] + [0, 0])[:3]); assert now > before, (now, before); before = now
        # The rows by which it finds the older one and refuses to go back hold the same number, and the product's code is this version's own.
        ups = [x for row in table(t / "a.msi", "Upgrade") for x in row[1:3] if x]; assert ups and set(ups) <= {want}, (v, ups)
        codes.add(has["ProductCode"])
    assert len(codes) == len(WANT), codes
    for v in ("26.256.1", "256.1", "26.255.65536", "26.65536", "26.x", "26.64-1", ""):
        r = make(v, t / "no.msi", stage); assert r.returncode and "is no version of an MSI" in r.stderr and not (t / "no.msi").exists(), (v, r.stderr)
print(f"msi_version.py: {len(WANT)} versions, each above the one before; 7 that are none refused")
