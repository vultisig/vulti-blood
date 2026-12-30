"""msi_probe.py OUT      variants of what lies in windows/pkg/msi.py's package: which of them a real Windows takes. For finding one fault; not for main."""
import os, random, shutil, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
top = ["vulti.exe", "vulti-native-host.exe", "vulti-mcp.exe", "symbols.otf", "LICENSE.txt", "NOTICE", "THIRD-PARTY-NOTICES.md"]
loc = [f"extension/_locales/{l}/messages.json" for l in "de en es fr it ja ko nl pl pt_BR zh_CN".split()]
ext = ["extension/" + x for x in ["background.js", "content.js", "manifest.json", "popup.html", "popup.js", "icons/icon-16.png", "icons/icon-32.png", "icons/icon-48.png", "icons/icon-128.png"]]
def v(name, files, big=0, icon=True):
    s = out / "stage"
    for f in files: (s / f).parent.mkdir(parents=True, exist_ok=True); (s / f).write_bytes(b"made up " + f.encode())
    if big: (s / files[0]).write_bytes(random.Random(1).randbytes(big))
    s.mkdir(exist_ok=True); shutil.copy(root / "windows/pkg/vulti.ico", s / "vulti.ico")
    r = subprocess.run([sys.executable, str(root / "windows/pkg/msi.py"), str(s), str(out / f"{name}.msi"), "Vulti Probe", "org.vulti.probe", "0.0.1", "x64"], env=os.environ | {"HOST": "com.vulti.probe", "SOURCE_DATE_EPOCH": "1798600000"}, capture_output=True, text=True)
    print(name, r.returncode, r.stderr[-300:]); shutil.rmtree(s)
v("1-top", top); v("2-ext", top + ext); v("3-loc", top + loc); v("4-all", top + ext + loc); v("5-topbig", top, 12 << 20); v("6-mid", top, 5 << 20)
for n in (12, 20, 30, 45): v(f"7-flat{n}", ["vulti.exe"] + [f"f{i}.txt" for i in range(n)])
for n in (5, 10, 15): v(f"8-dirs{n}", ["vulti.exe"] + [f"d{i}/f.txt" for i in range(n)])
