"""no_folder.py <APPLE_UI> <folders of `run.sh folders`> <new folder> [version]

The iPhone's first start, by which of its two places are there: `Support/own`, as `Library/Application Support/<name>` (VULTI_OWN, apple.patch), and `group`, the app group's.
A vault of the released version, whole; a part of it gone, with what it lay in or alone; a new phone; the released version installed and never given a vault.
A vault is offered only where both parts are; welcome, and with it new keys, only where there is nothing of a vault: everywhere else the store is not told, for which the
iPhone's main.m shows iOS's own page "Vault unavailable". Nothing is ever made in the places themselves but the three small files of a start."""
import os, pathlib, re, shutil, subprocess, sys
HERE = pathlib.Path(__file__).resolve().parent; app, made, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]); out.mkdir(); version = sys.argv[4] if len(sys.argv) > 4 else "v26.9"
src = (HERE / "app.py").read_text(); i = src.index("def apart"); exec(next(l for l in src.splitlines() if l.startswith("OWN = ")) + "\n" + src[i:src.index("\n\n", i)])
wrong = 0


def store(f, layout="homes"):
    g = f / "x"; shutil.copytree(made / version / layout, g); apart(g); (f / "Support").mkdir(); shutil.move(g / "own", f / "Support/own"); shutil.move(g / "group", f / "group"); shutil.rmtree(g)


def less(*gone, layout="homes"):
    def prepare(f):
        store(f, layout)
        for x in gone: shutil.rmtree(f / x)
    return prepare


def unused(slots):
    """As the released app leaves its two places before any vault (26.9), and, `slots`, after mac/ui-shell/keys/TestGroup.h's VBPrepareEmptyHome."""
    def prepare(f):
        for r in (f / "Support/own", f / "group"): (r / "homes/0").mkdir(parents=True); (r / "homes/0/home.json").write_text('{"v":1,"colour":"gold"}'); (r / "homes/moved").write_text("")
        if slots: (f / "Support/own/homes/0/slots").mkdir()
    return prepare


def start(what, prepare, want):
    global wrong
    f = out / re.sub(r"\W+", "-", what); f.mkdir(); prepare(f); before = {str(p.relative_to(f)) for p in f.rglob("*")}; s = out / "steps"; s.write_text("sleep\t1\nstate\ntree\nend\n")
    r = subprocess.run([app, "walk", f, s], capture_output=True, text=True, errors="replace", timeout=60, env={**os.environ, "VULTI_OWN": "Support/own"}); t = r.stdout + r.stderr
    got = "not told" if "the storage could not be told" in t else "the vault" if "hasMain true" in t else "welcome" if "AXButton Add vault" in t and "hasMain false" in t else t.strip()[-120:]
    new = {str(p.relative_to(f)) for p in f.rglob("*")} - before - {"test-key", "Support/own/had-vault", "group/device-name"}; good = got == want and not new; wrong += not good
    print("ok   " if good else "WRONG", f"{what}: {got}" + (f", and it should be {want}" if got != want else "") + (f"; it made {sorted(new)[:4]}" if new else ""), flush=True)


for layout in ("flat", "homes", "two"): start(f"{version}'s store, {layout}", less(layout=layout), "the vault")
for layout in ("homes", "two"):
    start(f"the app's own folder gone, {layout}", less("Support/own", layout=layout), "not told"); start(f"all of Application Support gone, {layout}", less("Support", layout=layout), "not told"); start(f"the group's gone, {layout}", less("group", layout=layout), "not told")
# A store from before there were homes has nothing in one place that tells of the other: the vault is offered, and no name opens it, as in the released app.
start("the app's own folder gone, flat", less("Support/own", layout="flat"), "the vault"); start("all of Application Support gone, flat", less("Support", layout="flat"), "the vault")
start("a new phone, without Application Support", lambda f: (f / "group").mkdir(), "welcome")
start("a new phone, with it", lambda f: ((f / "group").mkdir(), (f / "Support").mkdir()), "welcome")
start("an empty folder of ours beside a group with a vault", lambda f: (store(f), shutil.rmtree(f / "Support/own"), (f / "Support/own").mkdir()), "not told")
start(f"{version} that never had a vault", unused(False), "not told"); start(f"{version} that never had a vault, its slots folder made by TestGroup.h", unused(True), "welcome")
print(f"{wrong} wrong"); sys.exit(wrong > 0)
