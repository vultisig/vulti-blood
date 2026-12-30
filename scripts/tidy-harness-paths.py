#!/usr/bin/env python3
"""The move of the top-level harness-<name>/ folders to harness/<name>/, and of
the old top-level harness/ crate (the usage module's) to harness/usage/.

    scripts/tidy-harness-paths.py --move      git mv only (old layout)
    scripts/tidy-harness-paths.py --rewrite   every reference, once, right after --move
    scripts/tidy-harness-paths.py             old layout: both. New layout: only the
                                              names (harness-x -> harness/x), which is
                                              safe to repeat; `../` paths are listed,
                                              not changed.
    --explain                                 print each decision about a `../` path

For a branch made before the move: run it with no argument on the branch
(old layout), commit, then merge main. reports/tidy.md has the recipe.

What is rewritten, in every tracked text file except records (logs, results,
patches, proof receipts):
  1. harness-<name>      -> harness/<name>        for the known names
  2. harness-$m, harness-<module>, harness-{x}, harness-* -> harness/...
  3. harness/src, harness/tests, harness/Cargo.toml, harness/broken.txt
                         -> harness/usage/...
  4. inside a harness, a path that leaves it (../blood, "$(dirname "$0")/..",
     dirname(dirname(__file__)), ...) goes one level further up
  5. the edits listed in ONE_OFF, each a line no rule could decide
  6. the SHA-256 that verification/ keeps of a file this run changed (inputs.json, two
     digest lists, the package fingerprints of regressions.json). A Blood source may
     change in comment lines only: anything else stops the run.
"""
import hashlib, json, os, re, subprocess, sys

NAMES = """actlog agent-blood agent-net agent-tools behind blob code_import cosign csv ct device
emergency frost genpass health helpers idscan import-rust item keys kit list-rust list_model
login_page merge mldsa mlkem nonce-residue p256 p384 pairing passkey password_import picture
picture_gallery picture_key pqid psl quick rules seal seal3 share shares siterules sites sjson
sshroot sync totp unlock vault vault3 vaults xchacha""".split()

# Files that record what was run or seen: never rewritten.
RECORD = re.compile(r"""(\.log|\.bproof|\.recheck|\.spec\.lock|\.patch|\.diff|\.snapshot\.rs)$
    |(^|/)results/ |(^|/)evidence/ |^reports/.*\.(txt|tsv|json|jsonl|csv|out|err)$
    |^reports/archive/ |^scripts/tidy-harness-paths\.py$ |^reports/tidy\.md$ |^reports/tidy/""", re.X)

# What sits at the repository's root (a `../` chain that reaches one of these has left the harness).
ROOT = set("""blood seam vectors target BLOOD_VERSION crypto-seam reports PORTING.md PHASES.md README.md
checks verification mac ios android linux windows watch wear web-demo bindgen desktop android-blood
harness""".split())

def sh(*a):
    return subprocess.run(a, check=True, capture_output=True, text=True).stdout

def names_now():
    old = sorted(d[len("harness-"):] for d in os.listdir(".") if d.startswith("harness-") and os.path.isdir(d))
    return old, sorted(set(NAMES) | set(old))

def move(old):
    assert old, "no harness-* folder at the root: already moved"
    if os.path.isdir("harness"):
        sh("git", "mv", "harness", "harness-usage")
        old = old + ["usage"]
    os.mkdir("harness")
    for n in old:
        sh("git", "mv", "harness-" + n, "harness/" + n)

# ---------------------------------------------------------------- the rules

def token_rules(names):
    alt = "|".join(sorted(map(re.escape, names), key=len, reverse=True))
    return [
        # 1. a known name
        (re.compile(r"(?<![A-Za-z0-9_-])harness-(%s)(?![A-Za-z0-9_]|-[A-Za-z0-9])" % alt), r"harness/\1"),
        # 2. a computed name: harness-$m, harness-${m}, harness-<module>, harness-{x}, harness-*, 'harness-'+x
        (re.compile(r"(?<![A-Za-z0-9_-])harness-(?=[$<{*]|['\"] ?\+)"), "harness/"),
        (re.compile(r"(?<![A-Za-z0-9_-])harness-agent-(?=\*)"), "harness/agent-"),
        # 3. the old top-level crate
        (re.compile(r"(?<![A-Za-z0-9_-])harness/(?=(src|tests|Cargo\.toml|Cargo\.lock|broken\.txt)\b)"), "harness/usage/"),
    ]

CHAIN = re.compile(r"(?<![A-Za-z0-9_.])((?:\.\./)+)([A-Za-z0-9_.-]*)")
SH_DIRNAME = re.compile(r"""(\$\(dirname "?\$0"?\)"?)((?:/\.\.)*)(?![./A-Za-z0-9_])""")
PY_DIRNAME = re.compile(r"((?:os\.path\.dirname\()+)(os\.path\.abspath\(__file__\))(\)+)")

def inside(path):
    """(depth below the harness's own folder) for a file in harness/<name>/..., else None."""
    p = path.split("/")
    return len(p) - 3 if p[0] == "harness" and len(p) >= 3 else None

def leave_rules(path, text, notes):
    d = inside(path)
    if d is None:
        return text
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if ".." not in line and "dirname" not in line:
            continue
        manifest = "CARGO_MANIFEST_DIR" in line
        def chain(m):
            ups, first = m.group(1).count("../"), m.group(2)
            if first == "..":
                ups, first = ups + 1, ""
            sibling = first.startswith("harness-") and first[len("harness-"):] in NAMES
            # A path is relative to the file's folder (ups == d + 1 reaches the root) or to the
            # harness's own folder (`$here/..`, CARGO_MANIFEST_DIR, `cd harness-x` in a comment).
            if first in ROOT or sibling:
                out = ups == d + 1 or (ups == 1 and not os.path.exists(os.path.join(os.path.dirname(path), "..", first)))
            else:
                out = first == "" and ups == d + 1 and ("__file__" in line or "dirname" in line)
            if first in ROOT or sibling or ups > d:
                notes.append("%s %s:%d %s%s" % ("UP  " if out else "KEEP", path, i + 1, m.group(1), first))
            if out and sibling:
                return m.group(1) + first[len("harness-"):]      # ../harness-kit -> ../kit
            return ("../" + m.group(0)) if out else m.group(0)
        line = CHAIN.sub(chain, line)
        def shd(m):
            ups = m.group(2).count("/..")
            if ups == d + 1:
                notes.append("UP   %s:%d dirname $0 + %d" % (path, i + 1, ups))
                return m.group(1) + m.group(2) + "/.."
            return m.group(0)
        line = SH_DIRNAME.sub(shd, line)
        def pyd(m):
            n = m.group(1).count("dirname(")
            if n - 1 == d + 1:
                notes.append("UP   %s:%d dirname x%d of __file__" % (path, i + 1, n))
                return "os.path.dirname(" + m.group(0) + ")"
            return m.group(0)
        line = PY_DIRNAME.sub(pyd, line)
        new = line
        if d == 0:   # the script's own folder is `here`; the root was one up
            new = re.sub(r"(\$here|\$\{here\})/\.\.(?![/.A-Za-z0-9_])", r"\1/../..", new)
            new = new.replace('$(dirname "$here")', '$(dirname "$(dirname "$here")")')
            new = new.replace("$(cd .. && pwd)", "$(cd ../.. && pwd)")
        # HERE is the harness's folder, ROOT or REPO the repository's
        new = re.sub(r"^(ROOT|REPO) = os\.path\.dirname\(HERE\)$", r"\1 = os.path.dirname(os.path.dirname(HERE))", new)
        if new != line:
            notes.append("UP   %s:%d %s" % (path, i + 1, new.strip()[:80]))
            line = new
        lines[i] = line
    return "\n".join(lines)

# (file after the move, old text, new text): what no rule decides. Each is applied where found.
ONE_OFF = [
    ("Cargo.toml", 'members = ["harness", "harness/*",', 'members = ["harness/*",'),
    ("PORTING.md", "`blood/usage` and `harness/` (the first port)", "`blood/usage` and `harness/usage/` (the first port)"),
    ("PORTING.md", "`harness-m/`", "`harness/m/`"),
    ("scripts/loc.sh", '  d="$here/harness/$1"\n  [ "$1" = usage ] && d="$here/harness"\n', '  d="$here/harness/$1"\n'),
    ("scripts/loc.sh", "# harness/<module>/Cargo.toml, harness/ for usage, or the PIN of its", "# harness/<module>/Cargo.toml, or the PIN of its"),
    ("verification/inventory.py", "h='harness' if pkg=='usage' else 'harness/'+pkg", "h='harness/'+pkg"),
    # the root, from the kit's own folder
    ("harness/kit/src/lib.rs", """        .parent()
        .expect("harness/kit is one folder below the root")
""", """        .parent()
        .and_then(Path::parent)
        .expect("harness/kit is two folders below the root")
"""),
    ("harness/import-rust/src/lib.rs", 'here.parent().unwrap().join("target/import-runners")', 'here.parent().unwrap().parent().unwrap().join("target/import-runners")'),
    ("harness/helpers/ssh-broken.py", "ROOT = Path(__file__).resolve().parents[1]", "ROOT = Path(__file__).resolve().parents[2]"),
    ("harness/siterules/broken.py", '(HERE.parent / "blood/sites")', '(HERE.parent.parent / "blood/sites")'),
    # a workspace of one in a temporary folder: its names are its own, not the repository's
    ("harness/agent-net/scripts/cargo.sh", '"$dir/ws/harness/agent-net"', '"$dir/ws/agent-net"'),
    ("harness/agent-net/scripts/cargo.sh", 'members = ["harness/agent-net"]', 'members = ["agent-net"]'),
]

# Files in verification/ that hold the SHA-256 of other files (check-evidence.py and the
# stagers compare them). A digest is replaced only for a file this run changed.
DIGESTS = ["verification/inputs.json", "verification/cic/pair_port/blood.json", "verification/cic/vaultlife/source.sha256"]
REGRESSIONS = "verification/regressions.json"

def digest(b):
    return hashlib.sha256(b).hexdigest()

def fingerprints():
    if not os.path.exists(REGRESSIONS):
        return {}
    out = {}
    for pkg in json.load(open(REGRESSIONS)):
        # sweep.py sorts by the path below the package; os.walk order can differ: sort the same way
        h, folder = hashlib.sha256(), os.path.join("blood", pkg)
        found = []
        for dirpath, dirs, files in os.walk(folder):
            dirs[:] = [x for x in dirs if x != ".blood"]
            found += [os.path.join(dirpath, f) for f in files if f.endswith(".blood")]
        for p in sorted(found, key=lambda p: os.path.relpath(p, folder).split(os.sep)):
            h.update(os.path.relpath(p, folder).encode() + b"\0" + hashlib.sha256(open(p, "rb").read()).digest())
        out[pkg] = h.hexdigest()
    return out

def repin(was, before):
    """was: {old digest: path} of the files rewritten. before: package fingerprints before."""
    n = 0
    after = fingerprints()
    if after:
        raw = open(REGRESSIONS, "rb").read()
        text = raw.decode()
        for pkg, old in before.items():
            if after[pkg] != old and old in text:
                text = text.replace(old, after[pkg])
                n += 1
        if text.encode() != raw:
            open(REGRESSIONS, "w", encoding="utf-8", newline="").write(text)
            was[digest(raw)] = REGRESSIONS
    while True:
        again = False
        for f in DIGESTS:
            if not os.path.exists(f):
                continue
            raw = open(f, "rb").read()
            text = raw.decode()
            for old, path in list(was.items()):
                if old in text:
                    text = text.replace(old, digest(open(path, "rb").read()))
                    n += 1
            if text.encode() != raw:
                open(f, "w", encoding="utf-8", newline="").write(text)
                was[digest(raw)] = f
                again = True
        if not again:
            break
    return n

def rewrite(names, full, explain):
    rules = token_rules(names)
    notes, changed, was = [], [], {}
    before = fingerprints() if full else {}
    for path in sh("git", "ls-files", "-z").split("\0"):
        if not path or RECORD.search(path) or os.path.islink(path) or not os.path.isfile(path):
            continue
        raw = open(path, "rb").read()
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            continue
        new = text
        if full:
            new = leave_rules(path, new, notes)   # before the names: `../harness-kit` is still one token
        for rx, to in rules:
            new = rx.sub(to, new)
        if full:
            for f, a, b in ONE_OFF:
                if f == path and a in new:
                    new = new.replace(a, b)
        if new != text:
            if path.endswith(".blood"):
                # Blood source: comments only, line for line
                a, b = text.split("\n"), new.split("\n")
                assert len(a) == len(b), path
                for x, y in zip(a, b):
                    assert x == y or x.lstrip().startswith("//"), "%s: not a comment: %s" % (path, x)
            open(path, "w", encoding="utf-8", newline="").write(new)
            changed.append(path)
            was[digest(raw)] = path
    pins = repin(was, before) if full else 0
    if explain:
        print("\n".join(notes))
    print("%d files rewritten, %d stored digests of them replaced" % (len(changed), pins), file=sys.stderr)

def main():
    os.chdir(sh("git", "rev-parse", "--show-toplevel").strip())
    args = set(sys.argv[1:])
    old, names = names_now()
    if "--move" in args:
        return move(old)
    if "--rewrite" in args:
        return rewrite(names, True, "--explain" in args)
    if old:
        move(old)
        return rewrite(names, True, "--explain" in args)
    rewrite(names, False, False)
    out = subprocess.run(["git", "grep", "-nE", r"\.\./|dirname|\.parent", "--", "harness"], capture_output=True, text=True).stdout
    print("new layout: names rewritten. %d lines under harness/ walk upward; check those you added." % out.count("\n"), file=sys.stderr)

if __name__ == "__main__":
    main()
