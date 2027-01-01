#!/usr/bin/env python3
"""The browser extension as the experiment's own, so that it never talks to the real app, nor the real one to the experiment.

  own.py make [EXTENSION] TO   copies the extension to TO (which must not be there) with our key, name and host. EXTENSION: blood/ext/browser; any other is not taken, and that is
  own.py check BUNDLE          fails unless BUNDLE's copy is that, and nothing of the real app's is anywhere in BUNDLE

key.pub is the public half of a key made for this alone (2026-12-26). A browser makes the extension's id of it. The private half was
never written down: it would only be needed to publish the extension, which is not meant to happen.
Where the source comes from: blood/ext/browser.md.
The host is named in blood/ui_app/core/own_name.blood, and blood/ui_app/core/extension.blood takes the id from the manifest that is made here.
"""
import base64, hashlib, json, os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.dont_write_bytecode = True; sys.path.insert(0, str(ROOT / "release"))
import look
SOURCE = ROOT / "blood/ext/browser"
# From the one place that knows them; the app beside it has them from there too (release/names.py).
HOST, NAME = [subprocess.run(["sh", str(ROOT / "mac/ui-shell/own-name.sh"), n], stdout=subprocess.PIPE, text=True, check=True).stdout.strip() for n in ("HOST", "NAME")]
# A build in the released app's place (release/names.py) talks by that app's host, and lets its store copies in.
IN_ITS_PLACE = os.environ.get("VB_KIND") == "release" and os.environ.get("REPLACES_RELEASED") == "yes"
KEY = (Path(__file__).parent / "key.pub").read_text().strip()
# The app's own number (decision 103), which the browser's page of extensions shows, and not the 26.9 that blood/ext/browser came from.
VERSION = re.search(r"(?m)^VERSION=(\S+)$", (ROOT / "release/version").read_text())[1]
# The real app's, at 3f6bfc16: BrowserService.swift 13 to 25, extension/manifest.json and background.js.
REAL_HOST = "com.vulti.host"
REAL_IDS = ["lpoabbcehnneneflmhfkmfahdhieedgm", "cdjidhmjomifpbpcpkfaafcplpjeffge", "vulti@vulti.app"]
REAL_LINE = f'const NATIVE_HOST = "{REAL_HOST}";'
OUR_LINE = f'const NATIVE_HOST = "{HOST}";'


def die(why):
    sys.exit(f"extension: {why}")


def id_of(key):
    """Chrome's id for a manifest's `key`."""
    try:
        h = hashlib.sha256(base64.b64decode(key, validate=True)).hexdigest()
    except ValueError:
        die("the manifest's key is no key")
    return "".join(chr(97 + int(c, 16)) for c in h[:32])


def make(src, to):
    src, to = Path(src), Path(to)
    if to.exists():
        die(f"{to} is there already")
    if any(p.is_symlink() for p in src.rglob("*")):
        die("there is a link in the extension")
    if any(not (src / p.relative_to(SOURCE)).is_file() or p.read_bytes() != (src / p.relative_to(SOURCE)).read_bytes() for p in SOURCE.rglob("*") if p.is_file()):
        # Scripts give the released app's folder, whose version can be the same as ours.
        print(f"extension: {src} is not blood/ext/browser; taken from there", file=sys.stderr)
        src = SOURCE
    shutil.copytree(src, to, ignore=shutil.ignore_patterns(".DS_Store"))
    m = json.loads((to / "manifest.json").read_text())
    js = (to / "background.js").read_text()
    if js.count(REAL_LINE) != 1 or js.count(REAL_HOST) != 1:
        die("background.js does not name its host where this expects it: look at it, and mend this script")
    m["key"], m["name"], m["version"] = KEY, NAME, VERSION
    m.setdefault("action", {})["default_title"] = NAME
    # The add-on's id for Firefox is put in by the app when it installs the copy.
    (to / "manifest.json").write_text(json.dumps(m, indent=2, ensure_ascii=False) + "\n")
    (to / "background.js").write_text(js.replace(REAL_LINE, OUR_LINE))
    look.extension(to)


def said(folder, version=None):
    """The version of the extension in a folder (or the one it should have), and the number of what its worker and popup say to each other."""
    return "{}, API {}".format(version or json.loads((folder / "manifest.json").read_text()).get("version"), "/".join(re.findall(r"\bconst API\s*=\s*(\d+)", (folder / "background.js").read_text())) or "none")


def check(bundle):
    bundle = Path(bundle)
    wrong = []
    for p in sorted(bundle.rglob("*")):
        if p.is_file() and not p.is_symlink():
            b = p.read_bytes()
            for name in [] if IN_ITS_PLACE else [REAL_HOST, *REAL_IDS]:
                # Anywhere, for a program keeps its texts one behind the other with nothing between; and as UTF-16. None of ours has one of
                # them in it.
                if name.encode() in b or name.encode("utf-16-le") in b:
                    wrong.append(f"{p.relative_to(bundle)} has the real app's {name}")
    # In the app's resources, or in Safari's extension, from which the app takes them for the other browsers.
    for ext in [*bundle.rglob("BrowserExtension"), *bundle.rglob("VultiSafari.appex/Contents/Resources")]:
        try:
            m = json.loads((ext / "manifest.json").read_text())
            js = (ext / "background.js").read_text()
        except (OSError, ValueError) as e:
            wrong.append(f"the extension is not whole: {e}")
            continue
        if m.get("key") != KEY:
            wrong.append("the extension's key is not the experiment's")
        elif id_of(KEY) in REAL_IDS:
            wrong.append("the experiment's key is the real app's")
        # The blanks are out of the copy in Safari's extension (mac/ext/browser/slim.mjs).
        theirs, ours = said(ext), said(SOURCE, VERSION)
        if theirs != ours:
            wrong.append(f"{ext.relative_to(bundle)} is another version ({theirs}) than blood/ext/browser ({ours})")
        red = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("icons.py")), "check", str(ext)], capture_output=True, text=True)
        if red.returncode:
            wrong.append(red.stderr.strip())
        if re.findall(r"NATIVE_HOST\s*=\s*([^;\n]*)", js) != [f'"{HOST}"']:
            wrong.append(f"background.js does not ask for {HOST} alone")
    if wrong:
        die("; ".join(dict.fromkeys(wrong)))


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "make":
        make(*sys.argv[2:])
    elif len(sys.argv) == 3 and sys.argv[1] == "make":
        make(SOURCE, sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == "check":
        check(sys.argv[2])
    elif sys.argv[1:] == ["id"]:
        print(id_of(KEY))
    else:
        die("make [EXTENSION] TO | check BUNDLE | id")
