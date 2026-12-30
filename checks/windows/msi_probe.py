"""msi_probe.py OUT      variants of windows/pkg/msi.py's package over a few small files: which of them a real Windows takes. For finding one fault; not for main."""
import os, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); stage = out / "stage"; (stage / "sub").mkdir(parents=True)
for n in ["vulti.exe", "a.txt", "sub/b.txt"]: (stage / n).write_text("made up " + n + "\n" * 5000)
(stage / "vulti.ico").write_bytes((root / "windows/pkg/vulti.ico").read_bytes())
src = (root / "windows/pkg/msi.py").read_text()
loop = "for s in sql: "; sumline = [l for l in src.splitlines() if '"-s", name' in l][0]
A = src
def v(name, *pairs):
    t = A
    for a, b in pairs: assert t.count(a) >= 1, (name, a); t = t.replace(a, b)
    p = out / f"{name}.py"; p.write_text(t); r = subprocess.run([sys.executable, str(p), str(stage), str(out / f"{name}.msi"), "Vulti Probe", "org.vulti.probe", "0.0.1", "x64"], env=os.environ | {"HOST": "com.vulti.probe", "SOURCE_DATE_EPOCH": "1798600000"}, capture_output=True, text=True)
    print(name, r.returncode, r.stderr[-300:]); p.unlink()
nosql, nosum = (loop, "for s in []: "), (sumline, "")
v("1-raw", nosql, nosum); v("2-reg", ("for s in sql: ", "for s in sql[:5]: "), nosum); v("3-seq", (loop, "for s in sql[5:]: "), nosum); v("4-sum", nosql); v("5-all")
v("6-noscope", nosql, nosum, (' InstallScope="perUser"', "")); v("7-strings", nosql, nosum, ('Type="integer" Value="1"', 'Type="string" Value="1"'))
v("8-noreins", nosql, nosum, ('<Property Id="REINSTALLMODE" Value="amus"/>', "")); v("9-noclock", nosql, nosum, ('clock = [', 'clock = [] and ['))
v("A-nomajor", nosql, nosum, ('<MajorUpgrade DowngradeErrorMessage={q(f"A newer {name} is installed.")}/>', "")); v("B-noicon", nosql, nosum, (' Icon="vulti.ico"', ""))
v("C-noconds", nosql, nosum, ('<Property Id="BYEXE">', '<!-- '), ("</Condition>\n<Directory Id", "</Condition> -->\n<Directory Id"))
subprocess.run(["rm", "-r", str(stage)])
