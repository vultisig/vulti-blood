"""Copies of the keyring's code broken on purpose: each must be seen by services.py or by the package's own tests.   keyring_broken.py WORK-FOLDER   (blood on PATH)"""
import os, shutil, subprocess as sp, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; W = Path(sys.argv[1]); here = Path(__file__).resolve().parent
A, K = "agreed.blood", "keyring.blood"
BROKEN = [("the plain way is asked for first", K, "dbus.wire.text(linux_shell.agreed.NAME)", 'dbus.wire.text("plain")', "keyring"),
    ("any refusal is answered plainly", K, 'if e.name() != "org.freedesktop.DBus.Error.NotSupported" { b.close(); return .None }', "()", "plain"),
    ("a key of 1 is taken", A, "if high == 0 && y[0] < 2 { return false }", "", "plain"),
    ("a shared number loses its first zero", A, "std.crypto.hkdf_sha256_extract_into(salt, shared, mut prk)", "std.crypto.hkdf_sha256_extract_into(salt, if shared[0] == 0 { shared[1..] } else { shared[0..] }, mut prk)", "keyring"),
    ("the padding is not looked at", A, "if fill == 0 || fill > 16 || wrong != 0 { out.zeroize(); return .None }", "if fill > out.len() { return .Some(move out) }", None),
    ("the secret goes as it is", K, "if r.under { linux_shell.agreed.lock(r.key, iv, bytes) }", "if false { linux_shell.agreed.lock(r.key, iv, bytes) }", "keyring")]
missed = 0
for n, (what, f, a, b, part) in enumerate(BROKEN):
    d = W / str(n); shutil.rmtree(d, ignore_errors=True); d.mkdir(parents=True)
    for x, y in (("dbus", "dbus"), ("shell", "linux_shell"), ("probe", "linux_probe")): shutil.copytree(root / "linux/ui_shell" / x, d / y)
    p = d / "linux_shell" / f; t = p.read_text(); assert t.count(a) == 1, (what, t.count(a)); p.write_text(t.replace(a, b)); (d / "workspace.blood").write_text('Workspace { members: ["dbus", "linux_shell", "linux_probe"] }')
    r = sp.run(["blood", "test", "linux_shell"], cwd=d, capture_output=True, text=True) if part is None else sp.run(["blood", "build", "linux_probe.main", "-o", d / "probe"], cwd=d, capture_output=True, text=True)
    if part: 
        if r.returncode: sys.exit(f"{what}: it does not build\n{(r.stdout + r.stderr)[-800:]}")
        r = sp.run(["/usr/bin/python3.12", here / "services.py", d / "probe", part], capture_output=True, text=True)
    elif "refused=0" not in r.stdout + r.stderr: sys.exit(f"{what}: it does not build\n{(r.stdout + r.stderr)[-800:]}")
    said = [l[:110] for l in (r.stdout + r.stderr).splitlines() if l.startswith("FAIL") or "fail cases" in l]; missed += r.returncode == 0; print("seen  " if r.returncode else "MISSED", what, "->", said[:1], flush=True)
sys.exit(missed > 0)
