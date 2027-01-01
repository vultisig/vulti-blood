#!/usr/bin/env python3
"""names.py FOLDER     puts the names of this build (release/names.py) into the phone project's files in FOLDER, project.sh's copies. As they lie in ios/lab they
have the installed app's; each place is taken by what it is, all at once, so that a new name that holds an old one is not changed twice."""
import re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "release"))
import names

WAS = (("PHONE_GROUP", "group.org.vulti.blood.shared"), ("PHONE_SHARED", "org.vulti.blood.shared"), ("PHONE_ID", "org.vulti.blood"), ("NAME", "Vulti Blood"), ("SERVICE", "_vulti._tcp"), ("TEAM", "243DQ8379V"))


def put(folder, n):
    want = {was: n[k] for k, was in WAS}
    seen = dict.fromkeys(want, 0)
    def one(m): seen[m[0]] += 1; return want[m[0]]
    for f in sorted(p for p in Path(folder).iterdir() if p.suffix in (".plist", ".entitlements", ".yml")):
        # not inside a longer name: org.vulti.blood.autofill is the id and its end, org.vulti.bloodhound would be another
        f.write_text(re.sub("(?:" + "|".join(re.escape(was) for _, was in WAS) + r")(?![A-Za-z0-9_])", one, f.read_text()))
    for was, k in seen.items():
        if not k: sys.exit(f"names: the phone project has {was} nowhere")


if __name__ == "__main__":
    if len(sys.argv) != 2: sys.exit(__doc__)
    put(sys.argv[1], {k: names.names("ios", k)[k] for k, _ in WAS})
