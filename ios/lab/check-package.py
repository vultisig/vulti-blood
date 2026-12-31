"""Check the generated project before Xcode links a device update."""
from pathlib import Path
import plistlib
import subprocess
import sys

root = Path(sys.argv[1]).resolve()
phone = root / "phone"
project = root / "xcode"
bundle = "org.vulti.blood"
team = "243DQ8379V"
group = f"group.{bundle}.shared"
shared = f"{team}.{bundle}.shared"


def require(ok, reason):
    if not ok:
        sys.exit(f"iOS packaging: {reason}. Regenerate the device project.")


subprocess.run(["sh", str(Path(__file__).resolve().parents[1] / "ui_shell/check-device.sh"),
                str(phone)], check=True)
# Reject an old static library even when its generated sources have been replaced.
archive = (phone / "libapp.a").read_bytes()
require(b"org.vulti.blood.enclave" not in archive and shared.encode() in archive,
        "incompatible Keychain service in libapp.a")
own = Path("app/core/own_name.blood")
ext = root / "ioext/work/lib/ws"
require((phone / own).read_bytes() == (ext / own).read_bytes(),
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
        require(info.get("CFBundleName") == "Vulti Blood" and
                info.get("CFBundleIdentifier") == "$(PRODUCT_BUNDLE_IDENTIFIER)", "app identity changed")
        require([u.get("CFBundleURLSchemes") for u in info.get("CFBundleURLTypes", [])] == [["otpauth"]], "the app no longer takes setup links for 2FA codes")
