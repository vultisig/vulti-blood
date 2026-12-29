"""Compare shared Blood sources at the five 0.0.25 pins in a local fork."""
import os
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[2]
fork = Path(os.environ["BLOOD_SRC"]).resolve()
hosts = {
    "macOS": "blood/ui_app/workspace.sh",
    "Linux": "linux/ui_shell/workspace.sh",
    "Windows": "windows/ui_shell/workspace.sh",
    "iOS": "ios/ui_shell/workspace.sh",
    "Android": "android/ui_shell/toolkit.sh",
}
phone_extensions = {"step.blood", "view.blood", "window/shell.blood"}

# Apple Lab 42 adds Tab traversal limited to editable fields when Full
# Keyboard Access is off. Match only the reviewed blob pairs, including
# both versions of the mobile dispatch and viewport extensions. A change
# to any one of these files must still be reviewed against the other pins.
# Each entry pairs the Apple blob with the corresponding non-Apple blob.
field_tabs = {
    "routing/reveal.blood": {
        "12f75a45e18cc5da8e37cba99cd6e078b6be7f9e": "256ee7731770527c46cbbcc3bb3fd5f1925000bf",
    },
    "step.blood": {
        "c8504101f5b24c507972b28cb3be55130e8919b4": "7318061e5e0cd8450deb176648ebbe6699cbd583",
        "52bfb41ecf9fa76e17bc64b4749c294bc8b71e6a": "ce105f0d8ab17ab0da1f598685781defb2401688",
    },
    "view.blood": {
        "31f89655f251a2b274f97b5f4ecd1c88a18e7e38": "c52f6ff8c8509378e27d1af2cf40b0c1bfdd6a0b",
        "5449df0fa87c0455f88c2d330d6bb03f33942c40": "1536f7c5ec6d9e37c896ff59aaf9f3efab666e4a",
    },
    "window/core.blood": {
        "a4faef7f55bebbc2bc4aa53f1036568d6905c688": "4220500898b96ef5edd95dbf4c7b2e4e2c731c52",
    },
}


def sources(script):
    pins = re.findall(r"blood 0\.0\.25 .*?(?:UI_REV|PIN)=([0-9a-f]{40})", (root / script).read_text())
    if len(pins) != 1:
        raise SystemExit(f"Expected one 0.0.25 UI pin in {script}")
    tree = subprocess.check_output(
        ["git", "-C", fork, "ls-tree", "-r", pins[0] + ":pkg/ui"], text=True
    )
    files = {}
    for row in tree.splitlines():
        meta, name = row.split("\t", 1)
        if name.split("/")[0] in {"ios", "android", "macos", "linux", "windows"}:
            continue
        if name.endswith(".blood") and not name.endswith(("_tests.blood", "_test.blood", "/package.blood")) and name != "package.blood":
            files[name] = meta.split()[2]
    if not (phone_extensions | {"ui.blood"}) <= files.keys():
        raise SystemExit(f"Missing shared toolkit sources in {script}")
    return files


trees = {host: sources(path) for host, path in hosts.items()}
names = set().union(*trees.values())
common = 0
for name in sorted(names):
    values = {host: files.get(name) for host, files in trees.items()}
    if None not in values.values():
        if len(set(values.values())) == 1:
            common += 1
            continue
        apple = field_tabs.get(name, {})
        if (apple.get(values["macOS"]) == values["Linux"] == values["Windows"]
                and apple.get(values["iOS"]) == values["Android"]
                and ((values["macOS"] != values["iOS"]) == (name in phone_extensions))):
            print(f"Apple field navigation variant of {name}" +
                  (" with mobile extensions" if name in phone_extensions else ""))
            continue
        if (name in phone_extensions and values["iOS"] == values["Android"]
                and values["macOS"] == values["Windows"] == values["Linux"]):
            print(f"Mobile variant of {name}")
            continue
    raise SystemExit(f"Review divergence in {name}: {values}")
print(f"{common} of {len(names)} shared Blood UI files identical across all five pins")
