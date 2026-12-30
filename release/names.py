#!/usr/bin/env python3
"""release/names.py APP-FOLDER    what the app is called and which version it is, written into a workspace's app.

Always: core/build_version.blood, from release/version (the one place).
In a release build (VB_KIND=release): the values of core/own_name.blood's constants, each from the environment; one that
is not set, or is a lab's or the released app's, stops the build (release/lib.sh says which). Only lines of the form
`pub const NAME: str = "..."` are touched, the lines every packaging script reads with the same pattern; each must be
there exactly once. Test builds use the platform's installed identity."""
import os, re, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
app = Path(sys.argv[1])
ver = dict(l.split("=", 1) for l in (root / "release/version").read_text().splitlines() if re.match(r"[A-Z]+=", l))
(app / "core/build_version.blood").write_text(
    "// Made by release/names.py from release/version: the one place for both.\nnamespace app.build_kind\n\n"
    f'pub const VERSION: str = "{ver["VERSION"]}"\npub const BUILD: str = "{ver["BUILD"]}"\n'
    "/// What stands behind the version where an app says it: nothing once the owner has said VULTI_REVIEWED=yes for a release build.\n"
    f'pub const SAID: str = "{"" if os.environ.get("VB_KIND") == "release" and os.environ.get("VULTI_REVIEWED") == "yes" else ", an experiment"}"\n')
if os.environ.get("VB_KIND", "test") != "release":
    if os.environ.get("VB_FOR") == "ios":
        # The Mac screens sandbox and the installed iPhone app have different
        # identities. Apply this to both the host and its extension workspace.
        p = app / "core/own_name.blood"
        t = p.read_text()
        ident = "org.vulti.blood"
        for key, value in {
            "NAME": "Vulti Blood", "ID": ident, "SHARED": ident + ".shared",
            "SAFARI": ident + ".safari", "ACCOUNTS": "/Users/Shared/Vulti Blood",
            "HOST": "com.vulti.blood.host", "PHONE_ID": ident,
            "PHONE_SHARED": ident + ".shared", "PHONE_GROUP": "group." + ident + ".shared",
        }.items():
            line = f'pub const {key}: str = "{value}"'
            t, count = re.subn(rf'(?m)^pub const {key}: str = ".*"$', line, t)
            if count == 0 and key.startswith("PHONE_"):
                t += "\n" + line + "\n"
            elif count != 1:
                sys.exit(f"iOS: own_name.blood has {count} lines for {key}")
        p.write_text(t)
    sys.exit(0)

def env(name, what):
    r = subprocess.run(["sh", "-c", f'vb_root="$1"; . "$1/release/lib.sh"; vb_id {name} "" "$2"', "sh", str(root), what], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stderr.strip() or f"release: {name}")
    return r.stdout.strip()

name, ident, host = env("VULTI_APP_NAME", "the name people see"), env("VULTI_BUNDLE_ID", "the app's identifier"), env("VULTI_HOST_NAME", "the browsers' native messaging host")
# A store gives an extension its id at the first upload (reports/production/release-steps.md, B): 32 letters a to p; "-" says: not in that store.
stores = []
for var, what in (("VULTI_CHROME_ID", "the extension's id in the Chrome Web Store, or -"), ("VULTI_EDGE_ID", "the extension's id in Edge Add-ons, or -")):
    v = os.environ.get(var, "")
    if v != "-":
        v = env(var, what)
        if not re.fullmatch(r"[a-p]{32}", v): sys.exit(f"release: {var}={v} is no extension id (32 letters a to p), nor -")
        stores.append(v)
for v in (name, ident, host):
    if re.search(r'["\\$\n]', v): sys.exit(f"release: {v!r} cannot be a name")
team = env("VULTI_TEAM", "the Apple team") if "TEAM" in re.findall(r'(?m)^pub const (\w+): str', (app / "core/own_name.blood").read_text()) and (os.environ.get("VB_FOR") or os.uname().sysname) in ("ios", "macos", "Darwin") else ""
want = {"TEAM": team, "NAME": name, "ID": ident, "SHARED": f"{ident}.shared", "SAFARI": f"{ident}.safari", "ACCOUNTS": f"/Users/Shared/{name}", "HOST": host, "PICTURED": "", "STORE_IDS": " ".join(stores),
        "PHONE_ID": ident, "PHONE_GROUP": f"group.{ident}.shared", "PHONE_SHARED": f"{ident}.shared"}
p = app / "core/own_name.blood"; t = p.read_text()
for k, v in want.items():
    t, n = re.subn(rf'(?m)^pub const {k}: str = ".*"$', f'pub const {k}: str = "{v}"', t)
    if n != 1 and not (n == 0 and (k.startswith("PHONE_") or k == "TEAM")): sys.exit(f"release: own_name.blood has {n} lines for {k}")
left = [l for l in re.findall(r'(?m)^pub const \w+: str = ".*"$', t) if not any(l.startswith(f"pub const {k}:") for k in want)]
if left: sys.exit(f"release: own_name.blood has a name this script does not set: {left[0]}")
p.write_text(t)
