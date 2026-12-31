#!/usr/bin/env python3
"""changed.py <base commit>      which of the root workspace's packages a change can reach: for scripts/check.sh --changed.

Reads `git diff --name-only <base>` together with what is not committed, and prints one of
    NOTHING              no file of the change can reach a test of the root workspace
    WHOLE <why>          the map cannot place a file, or could not be made: everything is run
    SOME <packages>      the packages to test
then, where the change touches a module or a harness that has its tests outside the root workspace (Cargo.toml, exclude), a second line
    ELSEWHERE blood/frost (harness-frost has its own) ...
for these are NOT tested by the root's tests, and a green line must not read as if they were. On standard error: each file with what it
was taken for, and the packages left out.

The map is made from the tree each time, not kept in a list:
  * a file under one of NEEDS_NOTHING reaches no test of the root workspace;
  * a file under <a root package's folder>/ reaches that package and every root package that depends on it, however far;
  * a file under blood/<m>/, m one of the modules the root's tests load (scripts/build-blood.sh --list), reaches harness-<m>'s package, every
    root package whose sources name the library of m (Lib::...("m"), libvb_m), and those that depend on them; any other module is not placed;
  * a file under harness-<x>/ of a harness outside the root workspace, or under blood/<x>/ of its module, reaches no test here: ELSEWHERE;
  * anything else (Cargo.toml, Cargo.lock, BLOOD_VERSION, scripts/, seam/, vectors/, a module with no harness, a new top folder ...) is not placed. One file not placed: WHOLE.
"""
import json, os, re, subprocess, sys

# What reaches no test of the root workspace: the apps and their toolkits, the platform folders, reports and the other checks.
NEEDS_NOTHING = ("reports/", "blood/ui_app/", "blood/ui_ext/", "blood/ui_keys/", "blood/ui_proto/", "blood/ui_shell/", "ios/", "mac/",
                 "windows/", "android/", "linux/", "web/", "checks/", "release/", "verification/", ".github/",
                 "blood/i18n/", "blood/watch_phone/", "blood/ui_secure/", "blood/apple_glass/", "blood/ui_scout/")


def out(*a):
    return subprocess.run(a, check=True, capture_output=True, text=True).stdout


def main():
    base = sys.argv[1]
    root = out("git", "rev-parse", "--show-toplevel").strip()
    os.chdir(root)
    files = set(out("git", "diff", "--name-only", base).split("\n")) | set(out("git", "ls-files", "--others", "--exclude-standard").split("\n"))
    files.discard("")
    meta = json.loads(out("cargo", "metadata", "--format-version", "1", "--no-deps", "--offline"))
    members = set(meta["workspace_members"])
    pk = [p for p in meta["packages"] if p["id"] in members]
    folder = {os.path.relpath(os.path.dirname(p["manifest_path"]), root): p["name"] for p in pk}
    # Who depends on whom, among the root's own packages.
    users = {p["name"]: set() for p in pk}
    for p in pk:
        for d in p["dependencies"]:
            if d.get("path") and d["name"] in users:
                users[d["name"]].add(p["name"])

    def reach(names):
        seen, todo = set(), list(names)
        while todo:
            n = todo.pop()
            if n not in seen:
                seen.add(n)
                todo += users[n]
        return seen

    # Which packages name which Blood library.
    names = {}
    for d, n in folder.items():
        for top, _, fs in os.walk(d):
            if "/target" in top:
                continue
            for f in fs:
                if f.endswith((".rs", ".sh", ".toml")):
                    text = open(os.path.join(top, f), errors="replace").read()
                    for m in re.findall(r'Lib::\w+\(\s*"(\w+)"', text) + re.findall(r"libvb_(\w+)", text):
                        names.setdefault(m, set()).add(n)
    loaded = set(out("scripts/build-blood.sh", "--list").split())
    outside = set(re.findall(r'"(harness-[\w-]+)"', re.search(r"^exclude\s*=\s*\[(.*?)\]", open("Cargo.toml").read(), re.M | re.S).group(1)))
    packages, lost, elsewhere = set(), [], set()
    for f in sorted(files):
        if f.startswith(NEEDS_NOTHING):
            print(f"  {f}: reaches no test here", file=sys.stderr)
            continue
        hit = [d for d in folder if f.startswith(d + "/")]
        if hit:
            d = max(hit, key=len)
            got = reach({folder[d]})
            packages |= got
            print(f"  {f}: package {folder[d]}; with its users {len(got)}", file=sys.stderr)
            continue
        m = re.match(r"blood/(\w+)/", f)
        if m and m.group(1) in loaded:
            m = m.group(1)
            who = set(names.get(m, ())) | ({folder["harness-" + m]} if "harness-" + m in folder else set())
            if who:
                got = reach(who)
                packages |= got
                print(f"  {f}: module {m}, loaded by {' '.join(sorted(who))}; with their users {len(got)}", file=sys.stderr)
                continue
        h = re.match(r"(harness-[\w-]+)/", f)
        if h and h.group(1) in outside:
            elsewhere.add(f"{h.group(1)} (its own workspace)")
            print(f"  {f}: a harness outside the root workspace: not tested here", file=sys.stderr)
            continue
        if m and not isinstance(m, str) and "harness-" + m.group(1) in outside:
            elsewhere.add(f"blood/{m.group(1)} (harness-{m.group(1)} has its own)")
            print(f"  {f}: module {m.group(1)}, tested by harness-{m.group(1)} outside the root workspace: not tested here", file=sys.stderr)
            continue
        lost.append(f)
        print(f"  {f}: NOT PLACED", file=sys.stderr)
    if lost:
        print("WHOLE", f"{len(lost)} file(s) the map cannot place, the first: {lost[0]}")
    elif not packages:
        print("NOTHING")
    else:
        print("left out:", " ".join(sorted(set(users) - packages)), file=sys.stderr)
        print("SOME", " ".join(sorted(packages)))
    if elsewhere:
        print("ELSEWHERE", ", ".join(sorted(elsewhere)))


try:
    main()
except Exception as e:  # a manifest cargo cannot read, a commit git does not have: not placed
    print("WHOLE", "the map could not be made:", str(e).split("\n")[0][:120])
