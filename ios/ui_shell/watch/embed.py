#!/usr/bin/env python3
"""embed.py WATCH.app PHONE.app     puts a built watch app into the iPhone app, as Watch/<its name>, under ids that belong together.

The iPhone app's id is what its Info.plist has, and the watch app's is that and ".watch", as the extensions' are ".autofill" and ".share": which id the
Blood app has is the owner's to say (decision 73; release/lib.sh, VULTI_BUNDLE_ID), and iOS pairs the two by it.

It changes the copy's CFBundleIdentifier and WKCompanionAppBundleIdentifier, and refuses a watch app without what the nearby check needs. Whatever
signature the copy had is void: build.sh signs it for the simulator, and whoever signs a device build signs Watch/ first."""
import os, plistlib, shutil, sys
from pathlib import Path
die = lambda s: sys.exit(f"embed: {s}")
watch, phone = Path(sys.argv[1]), Path(sys.argv[2])
own = phone / "Info.plist"
if not (watch / "Info.plist").is_file(): die(f"{watch} is no built app")
info = plistlib.loads(own.read_bytes()); id_ = info["CFBundleIdentifier"]; mine = id_ + ".watch"
if (id_ == "org.vulti.app" or id_.startswith("org.vulti.app.")) != (os.environ.get("REPLACES_RELEASED") == "yes"): die(f"{id_} does not go with REPLACES_RELEASED={os.environ.get('REPLACES_RELEASED', '')}")
w = plistlib.loads((watch / "Info.plist").read_bytes())
if not w.get("WKApplication"): die("not a watch app (WKApplication)")
if os.environ.get("VB_WATCH_CORE") != "released" and not (watch / "words/THIRD-PARTY-NOTICES.md").is_file(): die("the watch app does not say whose work is in it: watch/drop-in.sh puts words/THIRD-PARTY-NOTICES.md there")
for k in ("NSNearbyInteractionUsageDescription", "NSBluetoothAlwaysUsageDescription"):
    for name, p in (("watch", w), ("iPhone", info)):
        if not p.get(k): die(f"the {name} app has no {k}")
# Apple takes the two only with one version.
for k in ("CFBundleShortVersionString", "CFBundleVersion"): w[k] = info[k]
w["CFBundleIdentifier"], w["WKCompanionAppBundleIdentifier"] = mine, id_
# Its keys go with its id, and are found by that name alone (watch/project.py): under another one the share is lost to an update.
if mine.encode() not in (watch / w["CFBundleExecutable"]).read_bytes():
    if id_ in ("org.vulti.app", "org.vulti.blood.upgrade"): die(f"the watch app's program does not keep its keys under {mine}: it was made for another id")
    print(f"embed: THE WATCH APP KEEPS ITS KEYS UNDER ANOTHER NAME THAN {mine}: nothing that an app of that id stored on a watch is found", file=sys.stderr)
to = phone / "Watch" / watch.name
shutil.rmtree(to, ignore_errors=True); to.parent.mkdir(exist_ok=True); shutil.copytree(watch, to, symlinks=True)
shutil.rmtree(to / "_CodeSignature", ignore_errors=True)
(to / "embedded.mobileprovision").unlink(missing_ok=True)
(to / "Info.plist").write_bytes(plistlib.dumps(w))
print(f"embed: {to.name} is {mine}, for {id_}")
