"""Check the generated project before Xcode links a device update."""
from pathlib import Path
import plistlib
import re
import subprocess
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "release"))
import names

root = Path(sys.argv[1]).resolve()
phone = root / "phone"
project = root / "xcode"
# check-device.sh, below, holds the workspace to the same names, and those of a build over the installed app to the record of it (release/installed).
name, bundle, team, group, service, bonjour = (names.names("ios", k)[k] for k in ("NAME", "PHONE_ID", "TEAM", "PHONE_GROUP", "PHONE_SHARED", "SERVICE"))
shared = f"{team}.{service}"
installed = "243DQ8379V.org.vulti.blood.shared"


def require(ok, reason):
    if not ok:
        sys.exit(f"iOS packaging: {reason}. Regenerate the device project.")


subprocess.run(["sh", str(Path(__file__).resolve().parents[1] / "ui_shell/check-device.sh"),
                str(phone)], check=True)
# Reject an old static library even when its generated sources have been replaced.
archive = (phone / "libapp.a").read_bytes()
require(b"org.vulti.blood.enclave" not in archive and shared.encode() in archive,
        "incompatible Keychain service in libapp.a")
require(shared == installed or installed.encode() not in archive, "libapp.a has the installed app's Keychain group")
# The app and the extensions are one library, with one set of names. The extensions' calls take the phone's shared service (ios/ext/lib.sh), which is not the Mac's in a
# build for the released app's store.
require(re.findall(r'(?m)^pub const PHONE_SHARED: str = "(.*)"$', (phone / "app/core/own_name.blood").read_text()) == [service]
        and re.findall(r"app\.own_name\.(\w+)\.clone\(\)", (phone / "app/fill_mac.blood").read_text()) == ["PHONE_SHARED"],
        "the extensions and app use different identities")

for target, suffix in [("App", ""), ("VultiAutoFill", ".autofill"), ("VultiShare", ".share")]:
    settings = plistlib.loads((project / (target + ".entitlements")).read_bytes())
    info = plistlib.loads((project / (target + ".plist" if suffix else "Info.plist")).read_bytes())
    keys = [shared] if suffix else [f"{team}.{bundle}", shared]
    require(settings.get("keychain-access-groups") == keys, f"{target} Keychain groups changed")
    require(settings.get("com.apple.security.application-groups") == [group], f"{target} app group changed")
    if suffix:
        require(info.get("CFBundleIdentifier") == bundle + suffix, f"{target} bundle ID changed")
        require(info.get("VultiAppGroup") == group and info.get("VultiSharedKeychainGroup") == shared,
                f"{target} vault settings changed")
    else:
        require(info.get("VultiFolder") == name and info.get("VultiAppGroup") == group, "the app's folder or group changed")
        require(bonjour in info.get("NSBonjourServices", []), "the app may not look for this vault's devices")
        require(info.get("CFBundleName") == name and
                info.get("CFBundleIdentifier") == "$(PRODUCT_BUNDLE_IDENTIFIER)", "app identity changed")
        require([u.get("CFBundleURLSchemes") for u in info.get("CFBundleURLTypes", [])] == [["otpauth"]], "the app no longer takes setup links for 2FA codes")
