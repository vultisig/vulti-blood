#!/usr/bin/env python3
"""embed.py WATCH.app PHONE.app     puts a built watch app into the iPhone app, as Watch/<its name>, under ids that belong together.

The iPhone app's id is what its Info.plist has, and the watch app's is that and ".watch", as the extensions' are ".autofill" and ".share": which id the
Blood app has is the owner's to say (decision 73; release/lib.sh, VULTI_BUNDLE_ID), and iOS pairs the two by it.

It changes the copy's CFBundleIdentifier and WKCompanionAppBundleIdentifier, and refuses a watch app without what the nearby check needs. Whatever
signature the copy had is void: build.sh signs it for the simulator, and whoever signs a device build signs Watch/ first."""
import plistlib, shutil, subprocess, sys
from pathlib import Path
die = lambda s: sys.exit(f"embed: {s}")
watch, phone = Path(sys.argv[1]), Path(sys.argv[2])
own = phone / "Info.plist"
if not (watch / "Info.plist").is_file(): die(f"{watch} is no built app")
info = plistlib.loads(own.read_bytes()); id_ = info["CFBundleIdentifier"]; mine = id_ + ".watch"
if id_ == "org.vulti.app" or id_.startswith("org.vulti.app."): die("those are the released app's")
w = plistlib.loads((watch / "Info.plist").read_bytes())
if not w.get("WKApplication"): die("not a watch app (WKApplication)")
for k in ("NSNearbyInteractionUsageDescription", "NSBluetoothAlwaysUsageDescription"):
    for name, p in (("watch", w), ("iPhone", info)):
        if not p.get(k): die(f"the {name} app has no {k}")
# Apple takes the two only with one version.
for k in ("CFBundleShortVersionString", "CFBundleVersion"): w[k] = info[k]
w["CFBundleIdentifier"], w["WKCompanionAppBundleIdentifier"] = mine, id_
to = phone / "Watch" / watch.name
shutil.rmtree(to, ignore_errors=True); to.parent.mkdir(exist_ok=True); shutil.copytree(watch, to, symlinks=True)
shutil.rmtree(to / "_CodeSignature", ignore_errors=True)
(to / "embedded.mobileprovision").unlink(missing_ok=True)
(to / "Info.plist").write_bytes(plistlib.dumps(w))
# Whose work is in it. The privacy manifest is its own; build.sh holds it to what the program calls.
subprocess.run([sys.executable, str(Path(__file__).resolve().parents[3] / "checks/notices/parts.py"), "put", "watch", str(to)], check=True)
print(f"embed: {to.name} is {mine}, for {id_}")
