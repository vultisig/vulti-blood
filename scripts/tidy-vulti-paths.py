#!/usr/bin/env python3
"""No path of one person's machine names the released app's sources.

    scripts/tidy-vulti-paths.py          rewrite, then let cargo write the lock files again and compare them
    scripts/tidy-vulti-paths.py --check  only say what still names such a path

1. Cargo.toml: `git = "file:///Users/dev/Dev/Vulti/vulti"` -> `git = "https://github.com/vultisig/vulti"`,
   the revisions as they are. Cargo then writes the lock files again; this script fails unless every lock file
   holds the same packages at the same versions and the same commits as before (only the address may differ).
   A session with a clone of its own and no network says so outside the repository:
       git config --global url."file:///<its clone>".insteadOf https://github.com/vultisig/vulti
       export CARGO_NET_GIT_FETCH_WITH_CLI=true
2. Scripts: where a default was /Users/dev/Dev/Vulti/vulti, it is $VULTI_REPO, else the folder `vulti` beside this
   repository (what scripts/sizes.sh always had; on the owner's Mac the same place as before).
Not touched: reports/, made-up paths in tests, and the one-off tools listed in reports/tidy.md."""
import os, re, subprocess, sys

OLD = "/Users/dev/Dev/Vulti/vulti"
URL = "https://github.com/vultisig/vulti"
SIDE = '$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti'
# (file, old, new): the lines that are not a shell default
ONE_OFF = [
    ("checks/fuzz/help/build.sh",
     'CARGO_NET_GIT_FETCH_WITH_CLI=true GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.https://github.com/vultisig/vulti.insteadOf" GIT_CONFIG_VALUE_0="file:///Users/dev/Dev/Vulti/vulti" \\\n', ""),
    ("harness/agent-tools/src/side.rs",
     'std::env::var("VB_JNA").unwrap_or("/Users/dev/Dev/Vulti/vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar".into())',
     'std::env::var("VB_JNA").unwrap_or_else(|_| format!("{}/bindings/kotlin-smoke/lib/jna-5.17.0.jar", std::env::var("VULTI_REPO").unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into())))'),
    ("harness/import-rust/src/lib.rs",
     'std::env::var("VB_JNA").unwrap_or("/Users/dev/Dev/Vulti/vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar".into())',
     'std::env::var("VB_JNA").unwrap_or_else(|_| format!("{}/bindings/kotlin-smoke/lib/jna-5.17.0.jar", std::env::var("VULTI_REPO").unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into())))'),
    ("harness/password_import/src/lib.rs",
     'const JNA: &str = "/Users/dev/Dev/Vulti/vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar";',
     'const JNA: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar");'),
    ("harness/sites/src/lib.rs",
     '.unwrap_or_else(|_| "/Users/dev/Dev/Vulti/vulti".into());',
     '.or_else(|_| std::env::var("VULTI_REPO")).unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../../vulti").into());'),
]

def sh(*a, **k):
    return subprocess.run(a, check=True, capture_output=True, text=True, **k).stdout

def files():
    return [f for f in sh("git", "ls-files", "-z").split("\0") if f and not f.startswith("reports/") and not f.startswith("scripts/tidy-")]

def left():
    out = []
    for f in files():
        try:
            for i, l in enumerate(open(f, encoding="utf-8"), 1):
                if "/Users/dev/" in l:
                    out.append("%s:%d" % (f, i))
        except (UnicodeDecodeError, IsADirectoryError, FileNotFoundError):
            pass
    return out

def locked(text):
    """A lock file as a set of (name, version, commit or registry source)."""
    out = set()
    for m in re.finditer(r'\[\[package\]\]\nname = "([^"]+)"\nversion = "([^"]+)"\n(?:source = "([^"]+)"\n)?', text):
        src = m.group(3) or ""
        if src.startswith("git+"):
            src = "git#" + src.rsplit("#", 1)[1]
        out.add((m.group(1), m.group(2), src))
    return out

def main():
    os.chdir(sh("git", "rev-parse", "--show-toplevel").strip())
    if "--check" in sys.argv:
        print("\n".join(left()) or "none"); return
    locks = [f for f in files() if f.endswith("Cargo.lock")]
    before = {f: locked(open(f).read()) for f in locks}
    n = 0
    for f in files():
        try:
            t = open(f, encoding="utf-8", newline="").read()
        except (UnicodeDecodeError, IsADirectoryError, FileNotFoundError):
            continue
        if OLD not in t:
            continue
        new = t
        if f.endswith("Cargo.toml"):
            new = new.replace('git = "file://%s"' % OLD, 'git = "%s"' % URL)
        elif f.endswith(".sh"):
            # ${X:-/Users/dev/Dev/Vulti/vulti}  and  ${X:-/Users/dev/Dev/Vulti/vulti/some/file}
            new = re.sub(r"\$\{(\w+):-%s(/[^}]*)?\}" % re.escape(OLD),
                         lambda m: "${%s:-${VULTI_REPO:-%s}%s}" % (m.group(1), SIDE, m.group(2) or "") if m.group(1) != "VULTI_REPO"
                         else "${VULTI_REPO:-%s}%s" % (SIDE, m.group(2) or ""), new)
        for g, a, b in ONE_OFF:
            if g == f and a in new:
                new = new.replace(a, b)
        if new != t:
            open(f, "w", encoding="utf-8", newline="").write(new); n += 1
    # cargo writes each lock file again where its manifest changed
    for f in locks:
        d = os.path.dirname(f) or "."
        if OLD not in open(f).read():
            continue
        if os.path.basename(f) != "Cargo.lock" or not os.path.exists(os.path.join(d, "Cargo.toml")):
            # a kept copy of a lock file (notes/workspace.Cargo.lock): the address alone
            t = open(f).read(); open(f, "w").write(t.replace("git+file://" + OLD, "git+" + URL)); continue
        subprocess.run(["cargo", "metadata", "--format-version", "1"], cwd=d, check=True, capture_output=True)
    bad = [f for f in locks if locked(open(f).read()) != before[f]]
    assert not bad, "a lock file holds other packages, versions or commits than before: %s" % bad
    if os.path.exists("verification/pin-inputs.py"):
        sh(sys.executable, "-B", "verification/pin-inputs.py")
    print("%d files rewritten, %d lock files the same packages and commits; still naming /Users/dev/: %d lines" % (n, len(locks), len(left())), file=sys.stderr)

if __name__ == "__main__":
    main()
