#!/usr/bin/env python3
"""release/extensions.py EXTENSION-SOURCE OUT    the browser extension as each store takes it. Called by release/build.sh extensions.

EXTENSION-SOURCE: blood/ext/browser (blood/ext/browser.md says where it comes from).
Writes   <name>-chrome-<version>.zip    Chrome Web Store   (no "key": the store gives the id)
         <name>-edge-<version>.zip      Edge Add-ons       (the same files; a store of its own, an id of its own)
         <name>-firefox-<version>.xpi   addons.mozilla.org (unsigned; Mozilla signs it)
         <name>-try-<version>.zip       only while VULTI_CHROME_ID is "-": to load unpacked beside a test build. It has the "key" of the app's own copy, so the app's
                                    host lets it in; the stores' files have no id that it knows before a store gave them one
Safari's is inside the Mac app. Changed against the source, and nothing else: the name, the version (release/version), the
native messaging host (the Blood app's, never the released app's), and for Firefox what the released app's own script
changes (scripts/build-extension.sh there). The same inputs give the same bytes: names sorted, the commit's time."""
import json, os, re, sys, zipfile
from pathlib import Path

sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
import look
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "checks/notices")); import parts
src, out = Path(sys.argv[1]), Path(sys.argv[2])
root = Path(__file__).resolve().parents[1]
name, host, gecko = os.environ["VB_NAME"], os.environ["VB_HOST"], os.environ["VB_GECKO"]
version, epoch = os.environ["VB_EXT_VERSION"], int(os.environ["SOURCE_DATE_EPOCH"])
REAL_LINE, REAL_HOST = 'const NATIVE_HOST = "com.vulti.host";', "com.vulti.host"

files = ["manifest.json", "background.js", "content.js", "popup.html", "popup.js"] + [f"icons/icon-{n}.png" for n in (16, 32, 48, 128)]
files += sorted(f"_locales/{d.name}/messages.json" for d in (src / "_locales").iterdir() if (d / "messages.json").is_file())
if any(p.is_symlink() for p in src.rglob("*")): sys.exit("extensions: there is a link in the extension")
js = (src / "background.js").read_text()
import subprocess
if subprocess.run([sys.executable, "-I", "-B", str(root / "mac/ui-shell/extension/icons.py"), "check", str(src)], env={k: v for k, v in os.environ.items() if k not in ("REPLACES_RELEASED", "VB_DRY_RUN")}).returncode: sys.exit("extensions: an icon of the source is not the red one")
if js.count(REAL_LINE) != 1 or js.count(REAL_HOST) != 1: sys.exit("extensions: background.js does not name its host where this expects it")
m = json.loads((src / "manifest.json").read_text())
assert m["manifest_version"] == 3 and m["background"] == {"service_worker": "background.js"}, "the manifest is not as expected"
m.pop("key"); m["name"] = name; m["version"] = version; m.setdefault("action", {})["default_title"] = name

def made(manifest):
    got = {f: (src / f).read_bytes() for f in files}
    # What the package is made from, and under which licences (decision 71; checks/notices/check.sh keeps them true).
    for n in ("LICENSE", "NOTICE", "THIRD-PARTY-NOTICES.md"): got[n] = (root / n).read_bytes()
    got["THIRD-PARTY-NOTICES.md"] = parts.worded(got["THIRD-PARTY-NOTICES.md"].decode()).encode()
    got["manifest.json"] = (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode()
    got["background.js"] = js.replace(REAL_LINE, f'const NATIVE_HOST = "{host}";').encode()
    for n in ("popup.html", "background.js"): got[n] = look.dressed(n, got[n].decode()).encode()
    for n in (16, 32, 48, 128): got[f"icons/icon-{n}.png"] = look.file(f"blood/ext/browser/icons/icon-{n}.png").read_bytes()
    return got

def pack(path, got):
    import time
    stamp = time.gmtime(max(epoch, 315532800))[:6]
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(got):
            i = zipfile.ZipInfo(f, stamp); i.compress_type = zipfile.ZIP_DEFLATED; i.external_attr = 0o100644 << 16; i.create_system = 3
            z.writestr(i, got[f])

fox = json.loads(json.dumps(m))
fox["background"] = {"scripts": ["background.js"]}
fox["browser_specific_settings"] = {"gecko": {"id": gecko, "strict_min_version": "128.0", "data_collection_permissions": {"required": ["none"]}}}
slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
out.mkdir(parents=True, exist_ok=True)
pack(out / f"{slug}-chrome-{version}.zip", made(m))
pack(out / f"{slug}-edge-{version}.zip", made(m))
pack(out / f"{slug}-firefox-{version}.xpi", made(fox))
if os.environ.get("VULTI_CHROME_ID") == "-":
    pack(out / f"{slug}-try-{version}.zip", made({**m, "key": (root / "mac/ui-shell/extension/key.pub").read_text().strip()}))
