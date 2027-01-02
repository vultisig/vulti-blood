#!/usr/bin/env python3
"""names.py FOLDER     puts the names of this build (release/names.py) into the phone project's files in FOLDER, project.sh's copies. As they lie in ios/lab they
have the installed app's; each place is taken by what it is, all at once, so that a new name that holds an old one is not changed twice."""
import os, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "release"))
import names

WAS = (("PHONE_GROUP", "group.org.vulti.blood.shared"), ("PHONE_SHARED", "org.vulti.blood.shared"), ("PHONE_ID", "org.vulti.blood"), ("NAME", "Vulti Blood"), ("SERVICE", "_vulti._tcp"), ("TEAM", "243DQ8379V"))


# What only some builds may ask Apple for. The profile of the app's id has to have each, or nothing is signed.
#   the links of vulti.org/c, by which the Camera app opens the app at a code: the site's file (site/.well-known/apple-app-site-association) names the released app alone.
#   joining a Wi-Fi network: the released app's id has it; for another id only with VB_WIFI_RIGHT=yes. The app reads in its Info.plist whether it is there: without it, no Join.
DOMAIN, WIFI = "com.apple.developer.associated-domains", "com.apple.developer.networking.HotspotConfiguration"


def rights(ident):
    """(the domain's, the Wi-Fi's) for an app with this id."""
    theirs = ident == names.released.names()["PHONE_ID"]
    return theirs, theirs or os.environ.get("VB_WIFI_RIGHT") == "yes"


def give(folder, ident):
    domain, wifi = rights(ident)
    new = (f"\t<key>{DOMAIN}</key>\n\t<array>\n\t\t<string>applinks:vulti.org</string>\n\t</array>\n" if domain else "") + (f"\t<key>{WIFI}</key>\n\t<true/>\n" if wifi else "")
    for name, text in (("App.entitlements", new), ("Info.plist", "\t<key>VultiJoinsWifi</key>\n\t<string>yes</string>\n" if wifi else "")):
        f = Path(folder) / name; t = f.read_text()
        if t.count("<dict>\n") < 1 or DOMAIN in t or WIFI in t or "VultiJoinsWifi" in t: sys.exit(f"names: {name} of the phone project is not as it was")
        f.write_text(t.replace("<dict>\n", "<dict>\n" + text, 1))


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
    n = {k: names.names("ios", k)[k] for k, _ in WAS}
    put(sys.argv[1], n); give(sys.argv[1], n["PHONE_ID"])
