#!/usr/bin/env python3
"""watch-core.py CHECKOUT KIT APP-ID ARCH ...     before the phone's project takes a watch app: two things that would cost a person the watch.

- Its share of the vault is found by the name of its key service alone, `<the app's id>.watch`, as 26.9 has org.vulti.app.watch. Under another name an update
  finds none.
- A watch gets no program from an app that has none for its processor: the older ones (arm64_32) would lose it."""
import plistlib, re, sys
from pathlib import Path
at, kit, app, *archs = sys.argv[1:]; at = Path(at); die = lambda s: sys.exit(f"watch-core: {s}")
named = re.findall(r'PasscodeKeychain\(service: "([^"]*)"\)', (at / "apple/Watch/WatchModel.swift").read_text())
if named != [f"{app}.watch"]: die(f"the watch app keeps its keys under {' and '.join(named) or 'no name'}, not {app}.watch: make it for this build's names (watch/project.py)")
all_ = plistlib.loads((at / kit / "Info.plist").read_bytes()).get("AvailableLibraries", [])
has = {a for l in all_ if l.get("SupportedPlatform") == "watchos" and "SupportedPlatformVariant" not in l for a in l.get("SupportedArchitectures", [])}
if not archs or set(archs) - has: die(f"{kit} has {' and '.join(sorted(has)) or 'nothing'} for a watch, and this build wants {' and '.join(archs)}")
