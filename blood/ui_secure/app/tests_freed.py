#!/usr/bin/env python3
"""Looks into every block the app frees while its own fast tests run (freed.c): what no walk reaches, sharing, a second device, agents, ssh, bots, import,
export, photos, a job that fails. Linux; about 5 minutes for each word on 4 cores.
  tests_freed.py <folder made by workspace.sh, for this alone> [password|setup key|emergency code ...]
In that folder's tests every password gets one long tail, and a setup key twice its length: a text of up to 23 bytes has no block of its own and is never seen
here. So one word finds all passwords. A few tests then fail that count letters; they are named, and what they do after that is not looked at.
Built with --release: without the optimiser a freed list has pieces of the stack in its unused room, which what ships has not.
A place whose first function is a test's or a stand-in's is left out. So is tests/whole_tests.blood, which types a secret into titles and dates too.
Not here: the tests with the tag `slow` (a restore, new keys as a picture), and what stays in memory without being freed (steps.py). Ends with 1 for any place."""
import collections, glob, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path
here = Path(__file__).absolute().parent.parent; ws = Path(sys.argv[1]).resolve(); room = Path(tempfile.mkdtemp(prefix="testsfreed")); so = room / "freed.so"
TAIL = " kelp-Vorn7 husk-Zq9 " + "tallow"
WORDS = {"password": (TAIL, 12), "setup key": ("JBSWY3DPEHPK3PXP", 14), "another setup key": ("GEZDGNBVGY3TQOJQ", 14), "emergency code": ("VULTIK1" + ":", 8)}
PASSWORDS = r"""(?:Test|Two|One|New|Other|Many|Race)-(?:\d|\$\w)[!?](?:[a-z]+(?: (?:lamp|comb|eve))?)|(?:other|shop|eve|new) pass \d+|a fifth password|changed 1|pw6-lamp-word-6
|another-pass-1|test phrase nine lamps|another phrase (?:here|of mine)|made[ -]up words|not a real key 1|secret-new|Qz7#harbour\.Velvet!19""".replace("\n", "")
for f in glob.glob(str(ws / "app/tests/*.blood")):
    s = old = Path(f).read_text()
    if TAIL in s: break
    if not f.endswith("whole_tests.blood"):
        # In texts alone, and not in a test's name.
        s = re.sub(r'(?<!test )r#".*?"#|(?<!test )"(?:[^"\\\n]|\\.)*"', lambda m: re.sub(PASSWORDS, lambda x: x[0] + TAIL, m[0]), s)
    for k in ("JBSWY3DPEHPK3PXP", "GEZDGNBVGY3TQOJQ"): s = re.sub(rf"\b{k}\b", k + k, s)
    if s != old: Path(f).write_text(s)
subprocess.run([shutil.which("clang-23") or "clang", "-std=c2x", "-O2", "-fno-omit-frame-pointer", "-shared", "-fPIC", here / "freed.c", "-o", so, "-ldl"], check=True)
OWN = re.compile(r"\w*_tests\.|device\.(Memory|Files|Png|Scrap)|walk\.|host\.(Table|Told|in_view)|helpers_app|a11y\w*\.|measures|layout\.|filer\.(Clerk|open_in|choose_in)|entry\.report")
bad = 0
for k in sys.argv[2:] or WORDS:
    word, piece = WORDS[k]; out = room / re.sub(r"\W", "_", k)
    env = dict(os.environ, LD_PRELOAD=str(so), FREED_TO=str(out), FREED_ONLY=".blood", FREED_PIECE=str(piece), FREED_WORD="".join("%02x" % (b ^ 0x5A) for b in word.encode()), BLOOD_NO_VERDICT_CACHE="1", BLOOD_KEEP_SYMS="1")
    said = subprocess.run(["blood", "test", "app", "--release", "--skip-tag", "slow", "--timeout", "300"], cwd=ws, env=env, capture_output=True, text=True); said = said.stdout + said.stderr
    if not Path(f"{out}.watched").exists(): sys.exit(f"{k}: nobody looked\n" + said[-1500:])
    found = subprocess.run([sys.executable, here / "freed.py", out], capture_output=True, text=True).stdout; at = collections.defaultdict(set)
    for p in re.split(r"(?m)^UTF-\d+ from \d+\n", found)[1:]:
        f = [re.sub(r"_[0-9a-f]{10,}$", "", l.strip()).replace("vulti_app_app.", "").replace("vulti_app_", "") for l in p.split("\n") if l.startswith("    ")]
        if f and re.match(r"~(device|filer)\.", f[0]) and OWN.match(f[0][1:]): continue
        f = [l for l in f if not re.match(r"~|std\.(Vec|Show|sync|text|update|mem|OrderedMap|om_|sys)|ui\.Hash", l)]
        if f and not OWN.match(f[0]): at[f[0]].add(" < ".join(f[1:4]))
    tests = re.findall(r"picked=(\d+) .*?failed=(\d+)", said)
    print(f"{k}: {len(at)} functions free one as it is; {tests[-1][0]} tests, {tests[-1][1]} fail with the longer words" if tests else f"{k}: the tests did not end\n" + said[-800:])
    for l in re.findall(r"assert(?:ion_| )failed in vulti_app:([^#\n]+)#", said): print("    failed: " + l)
    for f, w in sorted(at.items()): print(f"    {f}, {len(w)} ways: {sorted(w)[0]}")
    bad |= bool(at) or not tests
shutil.rmtree(room); sys.exit(1 if bad else 0)
