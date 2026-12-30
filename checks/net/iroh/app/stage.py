#!/usr/bin/env python3
"""stage.py WORKSPACE [WHAT]: a workspace of blood/net with the port of iroh and its test programs; the repository's own has neither. WHAT:
  app      iroh_check.main.main, for app.py (the default)
  silent   the same, but it connects and then says nothing;  wrong: its first byte is another;  eager: three more bytes come with
           the first one. app.py's parts `strangers` and `together` want these
  road     road_check.main.main with the port in the stand-in's place, for ../road/run.sh
Then `blood pkg fetch` and `blood build MAIN --release` there. WORKSPACE's folders `blood` and `checks` are made anew."""
import pathlib, shutil, sys

w, what = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2] if len(sys.argv) > 2 else "app"
repo = pathlib.Path(__file__).resolve().parents[4]
assert w != repo and what in ("app", "silent", "wrong", "eager", "road")
if w.exists() and any(w.iterdir()) and not (w / ".staged").exists(): sys.exit(f"{w} is not a workspace of this script")
w.mkdir(parents=True, exist_ok=True); (w / ".staged").touch()
for d in ("blood", "checks"):
    if (w / d).exists(): shutil.rmtree(w / d)
skip = shutil.ignore_patterns(".blood", "__pycache__", "*_tests.blood") if what != "app" else shutil.ignore_patterns(".blood", "__pycache__")
for d in ("blood/net", "blood/xchacha", "blood/mlkem", "checks/net/road", "checks/net/iroh/app"): shutil.copytree(repo / d, w / d, ignore=skip)
shutil.rmtree(w / "blood/net/nearby_apple")
for m in ("bonjour", "derp", "here", "tcp6"): (w / f"blood/net/{m}/tool.blood").unlink(missing_ok=True)
# bquic's tests want packages from outside (../stage.sh runs them).
for t in (w / "blood/net/iroh/quic").rglob("*_tests.blood"): t.unlink()
p = w / "blood/net/iroh/quic/package.blood"
p.write_text("\n".join(l for l in p.read_text().split("\n") if "test_" not in l))

def swap(path, old, new):
    s = (w / path).read_text(); assert s.count(old) == 1, (path, old); (w / path).write_text(s.replace(old, new))
engine = "blood/net/iroh/app/engine.blood"
if what == "silent": swap(engine, "let sent = e.dials[i].conn.write(s, [FIRST]) catch { _ => 0 }", "let sent = 1u64")
if what == "eager": swap(engine, "let sent = e.dials[i].conn.write(s, [FIRST]) catch { _ => 0 }", "let sent = (e.dials[i].conn.write(s, [FIRST, 5, 36, 67]) catch { _ => 0 }) / 4")
if what == "wrong": swap(engine, "const FIRST: u8 = 0x56\n", "const FIRST: u8 = 0x57\n")
if what == "road":
    shutil.copy(repo / "checks/net/iroh/road/stand.blood", w / "checks/net/road/stand.blood")
    swap("checks/net/road/package.blood", "    deps: [\n", """    deps: [
        Dep { name: "iroh_app", source: .Path { path: "../../../blood/net/iroh/app" }, caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler], allow_ffi: true }
""")
shutil.copy(repo / "checks/net/tailcat/package.lock", w / "package.lock")
(w / "workspace.blood").write_text('Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "blood/net/iroh/*", "checks/net/road", "checks/net/iroh/app"] }\n')
