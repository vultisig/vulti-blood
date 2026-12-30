#!/usr/bin/env python3
"""Can a module's harness fail? Builds copies of blood/<module>, each with one
line changed (harness/<module>/broken.txt), and runs the harness's test
programs against each. One that passes them all is not caught.

    scripts/broken.py <module> <folder outside the repo> <test program>... [-- names]

The test programs are built ones (cargo test --release --no-run says where).
The unchanged copy must pass first. broken.txt: blocks of four lines, a name,
the file, the text to replace (once in the file), the new text; blank between.
The environment is passed on: VB_DIFF_CASES and the like. The copies are cdylibs,
which clang compiles."""
import os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

module, scratch, rest = sys.argv[1], os.path.abspath(sys.argv[2]), sys.argv[3:]
names = rest[rest.index("--") + 1:] if "--" in rest else []
tests = rest[:rest.index("--")] if "--" in rest else rest
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
harness = f"{root}/harness/{module}"
blocks = [b.split("\n") for b in open(f"{harness}/broken.txt").read().strip().split("\n\n")]
assert all(len(b) == 4 for b in blocks), "blocks of four lines"

def run(block):
    name, file, old, new = block
    top = f"{scratch}/{name}"
    shutil.rmtree(top, ignore_errors=True)
    pkg = f"{top}/{module}"
    shutil.copytree(f"{root}/blood/{module}", pkg, ignore=shutil.ignore_patterns(".blood", "*_tests.blood"))
    if file:
        text = open(f"{pkg}/{file}").read()
        old, new = [s.replace("\\n", "\n").replace("\\u0020", " ") for s in (old, new)]
        assert text.count(old) == 1, f"{name}: {text.count(old)} times in {file}: {old}"
        open(f"{pkg}/{file}", "w").write(text.replace(old, new))
    lib = f"{top}/lib{module}.so"
    b = subprocess.run(["blood", "build", module, "--release", "--emit", "cdylib", "-o", lib], cwd=pkg, capture_output=True, text=True)
    if b.returncode:
        return name, f"DOES NOT BUILD: {(b.stdout + b.stderr)[-600:]}"
    env = dict(os.environ, **{f"VB_BLOOD_LIB_{module.upper()}": lib})
    said = []
    for t in tests:
        r = subprocess.run([t], cwd=harness, env=env, capture_output=True, text=True)
        if r.returncode:
            out = r.stdout + r.stderr
            n = max((int(x.replace(",", "")) for x in re.findall(r"([\d,]*\d) mismatch", out)), default=0)
            said.append(f"{os.path.basename(t)} ({f'{n:,} mismatches' if n else 'failed'})")
    shutil.rmtree(top, ignore_errors=True)
    return name, "caught by " + ", ".join(said) if said else "passes"

name, said = run(["unchanged", "", "", ""])
print(f"unchanged: {said}")
assert said == "passes"
todo = [b for b in blocks if not names or b[0] in names]
missed = 0
with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
    for name, said in pool.map(run, todo):
        missed += not said.startswith("caught")
        print(f"{name}: {said if said != 'passes' else 'NOT CAUGHT'}", flush=True)
print(f"{len(todo) - missed} of {len(todo)} caught")
sys.exit(missed > 0)
