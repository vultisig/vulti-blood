"""Compare shared Blood sources at the five native and one WebAssembly 0.0.25 pins in a local fork."""
import os
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[2]
fork = Path(os.environ["BLOOD_SRC"]).resolve()
hosts = {
    "Web": "blood/ui_app/workspace.sh",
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
        "c170f13227607a9d40a7d4269faefcc76f2ed16d": "fcb6e5256acabae4490fecc648e3e2a7200970ed",
        "a620600fdf5c820d3cff4dc4e89a47eb31791dfd": "e325bc1f00beebb5dc14fcd1c27de572f2f56dc9",
    },
    "view.blood": {
        "5bdc803aa9f3693c79c1d6d18508640603752b97": "7ea1e94462bd36c7e2f67455475fb50b9beea273",
        "fbce0d2d02d8b6ff54c741eb4cddc68a24b15968": "06a624678fdbe1f9a4a4f809706121325da9fb16",
    },
    "window/core.blood": {
        "a4faef7f55bebbc2bc4aa53f1036568d6905c688": "4220500898b96ef5edd95dbf4c7b2e4e2c731c52",
    },
}


def pin(host, script):
    pattern = (r'= web \]; then PIN=([0-9a-f]{40})' if host == "Web"
               else r"blood 0\.0\.25 .*?(?:UI_REV|PIN)=([0-9a-f]{40})")
    pins = re.findall(pattern, (root / script).read_text())
    if len(pins) != 1:
        raise SystemExit(f"Expected one {host} 0.0.25 UI pin in {script}")
    return pins[0]


def sources(host, script):
    rev = pin(host, script)
    tree = subprocess.check_output(
        ["git", "-C", fork, "ls-tree", "-r", rev + ":pkg/ui"], text=True
    )
    files = {}
    for row in tree.splitlines():
        meta, name = row.split("\t", 1)
        if name.split("/")[0] in {"ios", "android", "macos", "linux", "windows"}:
            continue
        if name.endswith(".blood") and not name.endswith(("_tests.blood", "_test.blood", "/package.blood")) and name != "package.blood":
            files[name] = meta.split()[2]
    if not (phone_extensions | {"ui.blood", "window/spins.blood"}) <= files.keys():
        raise SystemExit(f"Missing shared toolkit sources in {script}")
    return files


# The preview workspaces have no production host or phone dependency.
# Make sure their defaults still exercise the same toolkit as each phone.
for phone, script in (("iOS", "watch/apple-preview/workspace.sh"),
                      ("Android", "watch/view/workspace.sh")):
    defaults = re.findall(r"UI_REV:-([0-9a-f]{40})", (root / script).read_text())
    if defaults != [pin(phone, hosts[phone])]:
        raise SystemExit(f"Match {script} to the {phone} UI pin")

trees = {host: sources(host, path) for host, path in hosts.items()}
names = set().union(*trees.values())
common = 0
for name in sorted(names):
    values = {host: files.get(name) for host, files in trees.items()}
    if None not in values.values():
        if name != "window/spins.blood" and len(set(values.values())) == 1:
            common += 1
            continue
        # LLVM 19 needs the WebAssembly binary16 stroke comparison.
        # Restrict the exception to this reviewed implementation pair.
        if (name == "window/spins.blood"
                and values["Web"] == "c073187926b0fca0ad04fa304918b09f89fb4197"
                and all(blob == "27ecd3084ac483e0767106fd4d47a5273a9d5ca5"
                        for host, blob in values.items() if host != "Web")):
            print(f"WebAssembly stroke comparison variant of {name}")
            continue
        apple = field_tabs.get(name, {})
        if (apple.get(values["macOS"]) == values["Linux"] == values["Windows"] == values["Web"]
                and apple.get(values["iOS"]) == values["Android"]
                and ((values["macOS"] != values["iOS"]) == (name in phone_extensions))):
            print(f"Apple field navigation variant of {name}" +
                  (" with mobile extensions" if name in phone_extensions else ""))
            continue
        if (name in phone_extensions and values["iOS"] == values["Android"]
                and values["macOS"] == values["Windows"] == values["Linux"] == values["Web"]):
            print(f"Mobile variant of {name}")
            continue
    raise SystemExit(f"Review divergence in {name}: {values}")
print(f"{common} of {len(names)} shared Blood UI files identical across all six pins")
