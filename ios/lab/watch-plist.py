#!/usr/bin/env python3
"""watch-plist.py FROM APP-ID TO [NAME]     the watch app's Info.plist for the phone's project: the released one's, with the Blood iPhone app as its companion.
Refuses the released app's id without REPLACES_RELEASED=yes, and a file without the texts for the nearby check or with an id or a version of its own."""
import os, plistlib, sys
src, app, to = sys.argv[1:4]; name = (sys.argv[4:] or ["Vulti Blood"])[0]
p = plistlib.load(open(src, "rb"))
if (app == "org.vulti.app" or app.startswith("org.vulti.app.")) and os.environ.get("REPLACES_RELEASED") != "yes": sys.exit("watch-plist: that is the released app's id")
for k, v in {"CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)", "CFBundleShortVersionString": "$(MARKETING_VERSION)", "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)", "WKApplication": True}.items():
    if p.get(k) != v: sys.exit(f"watch-plist: {k} is {p.get(k)!r}, not {v!r}")
for k in ("NSNearbyInteractionUsageDescription", "NSBluetoothAlwaysUsageDescription", "WKCompanionAppBundleIdentifier"):
    if not p.get(k): sys.exit(f"watch-plist: no {k}")
p["WKCompanionAppBundleIdentifier"] = app; p["CFBundleDisplayName"] = name
plistlib.dump(p, open(to, "wb"))
