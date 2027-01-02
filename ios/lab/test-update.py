"""Exercise the actual packaging gates using a generated project, without a device."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

stage = Path(sys.argv[1]).resolve()
repo = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    entry = "phone/app/main.blood"
    names = "phone/app/core/own_name.blood"
    ext = "ioext/work/lib/ws/app/core/own_name.blood"
    plist = "xcode/VultiAutoFill.plist"
    for rel in [entry, names, ext, *["xcode/" + p.name for p in (stage / "xcode").iterdir()
                                   if p.suffix in (".plist", ".entitlements")]]:
        (tmp / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(stage / rel, tmp / rel)
    archive = tmp / "phone/libapp.a"
    archive.symlink_to(stage / "phone/libapp.a")
    for rel in ["ios/lab/check-package.py", "ios/lab/names.py", "ios/ui_shell/check-device.sh", "ios/ui_shell/main.m", "mac/ui-shell/keys/TestGroup.h", "release/names.py",
                "release/released.py", "release/released-names", "release/installed", "release/version", "release/capture", "blood/ui_app/core/own_name.blood"]:
        (tmp / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(repo / rel, tmp / rel)
    check = [sys.executable, str(tmp / "ios/lab/check-package.py"), str(tmp)]
    subprocess.run(check, check=True)
    sys.path.insert(0, str(repo / "release"))
    import names as made
    name, bundle, shared, safari, team = (made.names("ios", k)[k] for k in ("NAME", "PHONE_ID", "PHONE_SHARED", "SAFARI", "TEAM"))
    header = "mac/ui-shell/keys/TestGroup.h"
    cases = [
        (names, f'NAME: str = "{name}"', f'NAME: str = "{name} Screens"'),
        (names, safari, "org.vulti.blood.other.safari"),
        (entry, f'service: "{bundle}"', f'service: "{bundle}.enclave"'),
        ("ios/ui_shell/main.m", 'Support/%@", NSHomeDirectory()', 'Support/%@/enclave", NSHomeDirectory()'),
        ("ios/ui_shell/main.m", 'infoDictionary[@"VultiFolder"]', 'infoDictionary[@"CFBundleDisplayName"]'),
        (header, '*service = @"org.vulti.blood"', '*service = @"org.vulti.blood.enclave"'),
        (header, "return VBNamedGroup(home);", "return nil;"),
        (ext, shared, f"{bundle}.screens.shared"),
        ("xcode/App.entitlements", f"group.{shared}", f"group.{bundle}.screens.shared"),
        ("xcode/Info.plist", f"<key>VultiFolder</key>\n\t<string>{name}<", f"<key>VultiFolder</key>\n\t<string>{name} Screens<"),
        ("xcode/Info.plist", "<key>VultiAppGroup</key>", "<key>VultiOtherGroup</key>"),
        (plist, f"{team}.{shared}", f"{team}.{bundle}.other"),
    ]
    # A right that this build has not, and one that it does not speak of.
    cases += [("xcode/App.entitlements", "<dict>\n", "<dict>\n\t<key>com.apple.developer.associated-domains</key>\n\t<array>\n\t\t<string>applinks:example.org</string>\n\t</array>\n"),
              ("xcode/Info.plist", "<dict>\n\t<key>", "<dict>\n\t<key>VultiJoinsWifi</key>\n\t<string>no</string>\n\t<key>")]
    # One build's name in the other: the installed app's in the rehearsal of the update, and the rehearsal's in the installed app.
    other = "org.vulti.blood" if bundle != "org.vulti.blood" else "org.vulti.blood.upgrade"
    cases += [(entry, f'service: "{shared}"', f'service: "{other}.shared"'), (plist, f"<string>group.{shared}<", f"<string>group.{other}.shared<"),
              ("xcode/App.entitlements", f"<string>{team}.{bundle}<", f"<string>{team}.{other}<")]
    for rel, old, new in cases:
        path = tmp / rel
        good = path.read_text()
        if old not in good:
            sys.exit(f"Missing test input in {rel}: {old}")
        path.write_text(good.replace(old, new))
        result = subprocess.run(check, capture_output=True, text=True)
        if result.returncode == 0 or not any(h in result.stderr for h in ("Incompatible Vulti Blood", "iOS packaging:")):
            sys.exit(f"Expected identity check to reject {rel}: {result.stderr}")
        path.write_text(good)
    subprocess.run(check, check=True)
    # An old build directory can have current source and a stale static library.
    archive.unlink()
    archive.write_bytes(f"{team}.{shared}\0org.vulti.blood.enclave\0".encode())
    stale = subprocess.run(check, capture_output=True, text=True)
    if stale.returncode == 0 or "incompatible Keychain service in libapp.a" not in stale.stderr:
        sys.exit(f"Expected rejection of stale static library: {stale.stderr}")
    print(f"Verified device profile and rejected {len(cases) + 1} incompatible updates")
