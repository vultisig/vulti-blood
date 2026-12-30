#!/usr/bin/env python3
"""Decision 75: the folder web-demo/ is wasm/, and reports/web/ is reports/wasm/.

    scripts/tidy-wasm-rename.py --move      git mv only
    scripts/tidy-wasm-rename.py --rewrite   every reference, right after --move
    scripts/tidy-wasm-rename.py             both (old layout); in the new layout, the names only, safe to repeat

Rewritten in every tracked text file: `web-demo` as a name of its own -> `wasm`, `reports/web` -> `reports/wasm`.
Left as they are: records (logs, patches, results, reports/archive, the owner's decisions, the ledger's two made
files, which checks/ledger/build.py writes again from main); the built page, wasm/page/, whose files are stamped
(wasm/stamp.py --check) and are built again by the wasm session; the words "web demo" in prose and on the page.
A Blood source may change in comment lines only, but for blood/ui_app/core/components.blood, which
blood/ui_app/components.py writes again from THIRD-PARTY-NOTICES.md. Then verification/pin-inputs.py records the
digests of what verification/ pins."""
import os, re, subprocess, sys

RECORD = re.compile(r"""(\.log|\.bproof|\.recheck|\.spec\.lock|\.patch|\.diff)$ |(^|/)results/ |(^|/)evidence/
    |^reports/archive/ |^reports/decisions\.md$ |^reports/ledger\.(md|tsv)$ |^reports/tidy\.md$ |^reports/tidy/
    |^scripts/tidy-[a-z-]+\.py$ |^(web-demo|wasm)/page/""", re.X)
RULES = [
    (re.compile(r"(?<![A-Za-z0-9_-])web-demo(?![A-Za-z0-9_-])"), "wasm"),
    (re.compile(r"(?<![A-Za-z0-9_-])reports/web(?![A-Za-z0-9_-])"), "reports/wasm"),
]
MADE = "blood/ui_app/core/components.blood"

def sh(*a):
    return subprocess.run(a, check=True, capture_output=True, text=True).stdout

def move():
    assert os.path.isdir("web-demo") and not os.path.exists("wasm"), "already moved, or a wasm/ is in the way"
    sh("git", "mv", "web-demo", "wasm")
    if os.path.isdir("reports/web"):
        sh("git", "mv", "reports/web", "reports/wasm")

def rewrite():
    n = 0
    for path in sh("git", "ls-files", "-z").split("\0"):
        if not path or RECORD.search(path) or path == MADE or os.path.islink(path) or not os.path.isfile(path):
            continue
        try:
            text = open(path, encoding="utf-8", newline="").read()
        except UnicodeDecodeError:
            continue
        new = text
        for rx, to in RULES:
            new = rx.sub(to, new)
        if new != text:
            if path.endswith(".blood"):
                a, b = text.split("\n"), new.split("\n")
                for x, y in zip(a, b):
                    assert x == y or x.lstrip().startswith("//"), "%s: not a comment: %s" % (path, x)
            open(path, "w", encoding="utf-8", newline="").write(new)
            n += 1
    # the list of areas in the reports' index
    p = "reports/README.md"
    if os.path.exists(p):
        t = open(p, encoding="utf-8").read()
        if "wear/ web/ windows/" in t:
            open(p, "w", encoding="utf-8").write(t.replace("walks/ watch/ wear/ web/ windows/", "walks/ wasm/ watch/ wear/ windows/"))
            n += 1
    if os.path.exists("blood/ui_app/components.py"):
        sh(sys.executable, "blood/ui_app/components.py")
    if os.path.exists("verification/pin-inputs.py"):
        sh(sys.executable, "-B", "verification/pin-inputs.py")
    print("%d files rewritten" % n, file=sys.stderr)

def main():
    os.chdir(sh("git", "rev-parse", "--show-toplevel").strip())
    args = set(sys.argv[1:])
    if "--move" in args:
        return move()
    if "--rewrite" not in args and os.path.isdir("web-demo"):
        move()
    rewrite()

if __name__ == "__main__":
    main()
