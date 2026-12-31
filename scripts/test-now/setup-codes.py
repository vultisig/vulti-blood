#!/usr/bin/env python3
"""setup-codes.py mac|iphone APP      whether the system can offer the built APP where a site's 2FA code is set up ("Set Up Codes In"): exit 1 and what is
missing if not. Its Info.plist has to claim `otpauth` as the released 26.9 does (one URL type, Editor, no LSHandlerRank: the released app has none there), and
AutoFill's, where it is inside, to give passwords, passkeys and one-time codes. It reads two files and asks the system nothing."""
import plistlib, sys
from pathlib import Path
kind, app = sys.argv[1], Path(sys.argv[2])
inside = app / "Contents" if kind == "mac" else app
info = plistlib.loads((inside / "Info.plist").read_bytes()); bad = []
want = [{"CFBundleTypeRole": "Editor", "CFBundleURLName": info["CFBundleIdentifier"] + ".otpauth", "CFBundleURLSchemes": ["otpauth"]}]
if info.get("CFBundleURLTypes") != want: bad.append(f"the app's CFBundleURLTypes are {info.get('CFBundleURLTypes')}, not {want}")
fill = inside / "PlugIns/VultiAutoFill.appex" / ("Contents/Info.plist" if kind == "mac" else "Info.plist")
if fill.exists():
    e = plistlib.loads(fill.read_bytes())["NSExtension"]
    can = e.get("NSExtensionAttributes", {}).get("ASCredentialProviderExtensionCapabilities", {})
    for k in ("ProvidesPasswords", "ProvidesPasskeys", "ProvidesOneTimeCodes"):
        if can.get(k) is not True: bad.append(f"AutoFill's Info.plist lacks {k}")
elif kind == "iphone": bad.append("AutoFill is not inside")
for b in bad: print(f"setup-codes: {b}", file=sys.stderr)
print("setup codes: the app claims otpauth" + (", AutoFill gives codes" if fill.exists() else "; without AutoFill") if not bad else "setup codes: NOT as it has to be")
sys.exit(bool(bad))
