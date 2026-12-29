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
        if (name in phone_extensions and values["iOS"] == values["Android"]
                and values["macOS"] == values["Windows"] == values["Linux"]):
            print(f"Mobile variant of {name}")
            continue
    raise SystemExit(f"Review divergence in {name}: {values}")
print(f"{common} of {len(names)} shared Blood UI files identical across all five pins")
