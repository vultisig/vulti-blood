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
    for rel in ["ios/lab/check-package.py", "ios/ui_shell/check-device.sh",
                "ios/ui_shell/main.m", "mac/ui-shell/keys/TestGroup.h"]:
        (tmp / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(repo / rel, tmp / rel)
    check = [sys.executable, str(tmp / "ios/lab/check-package.py"), str(tmp)]
    subprocess.run(check, check=True)
    cases = [
        (names, 'NAME: str = "Vulti Blood"', 'NAME: str = "Vulti Blood Screens"'),
        (names, "org.vulti.blood.safari", "org.vulti.blood.screens.safari"),
        (entry, 'service: "org.vulti.blood"', 'service: "org.vulti.blood.enclave"'),
        ("ios/ui_shell/main.m", 'Support/%@", NSHomeDirectory()', 'Support/%@/enclave", NSHomeDirectory()'),
        ("mac/ui-shell/keys/TestGroup.h", '*service = @"org.vulti.blood"', '*service = @"org.vulti.blood.enclave"'),
        (ext, "org.vulti.blood.shared", "org.vulti.blood.screens.shared"),
        ("xcode/App.entitlements", "group.org.vulti.blood.shared", "group.org.vulti.blood.screens.shared"),
        (plist, "243DQ8379V.org.vulti.blood.shared", "243DQ8379V.org.vulti.blood.other"),
    ]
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
    archive.write_bytes(b"243DQ8379V.org.vulti.blood.shared\0org.vulti.blood.enclave\0")
    stale = subprocess.run(check, capture_output=True, text=True)
    if stale.returncode == 0 or "incompatible Keychain service in libapp.a" not in stale.stderr:
        sys.exit(f"Expected rejection of stale static library: {stale.stderr}")
    print(f"Verified device profile and rejected {len(cases) + 1} incompatible updates")
