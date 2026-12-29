#!/usr/bin/env python3
"""Stage the phone's existing Blood catalogs and the Android 13 app language list."""
import json
from pathlib import Path
import re
import runpy
import shutil
import struct
import sys
import xml.etree.ElementTree as ET

here = Path(__file__).resolve().parent
blood = here.parents[1] / "blood"
words, out = map(Path, sys.argv[1:])
source = (blood / "ui_app/core/words.blood").read_text()
supported = json.loads(re.search(r"pub const LANGUAGES: .* = (\[.*\])", source)[1])
tool = runpy.run_path(str(blood / "i18n/pack.py"))
packed = tool["pack"](words)

# Match the Android asset reader and the directory and block limits in Words.read.
blocks = struct.unpack_from("<I", packed, 4)[0]
if (len(packed) > 16 << 20 or blocks > 64 or
        any(struct.unpack_from("<I", packed, 24 + 20 * i)[0] > 4194304 for i in range(blocks))):
    raise SystemExit("Words table exceeds the phone reader limits")
assets = out / "assets"
(assets / "words").mkdir(parents=True)
shutil.copyfile(words / "en.json", assets / "words/en.json")
(assets / "words.pack").write_bytes(packed)

# The built-in English fallback remains available. Ignore unrelated tables and
# empty translations. Leave English-only packages without a language picker.
tags = ["en"]
for tag in supported:
    path = words / f"{tag}.json"
    if tag != "en" and path.is_file() and tool["entries"](path):
        tags.append(tag)
stage = out / "localized"
shutil.copytree(here / "res", stage / "res")
manifest = stage / "AndroidManifest.xml"
if len(tags) == 1:
    shutil.copyfile(here / manifest.name, manifest)
else:
    android = "http://schemas.android.com/apk/res/android"
    ET.register_namespace("android", android)
    config = ET.Element("locale-config")
    for tag in tags:
        ET.SubElement(config, "locale", {f"{{{android}}}name": tag})
    ET.ElementTree(config).write(stage / "res/xml/app_locales.xml", encoding="utf-8")
    tree = ET.parse(here / manifest.name)
    tree.find("application").set(f"{{{android}}}localeConfig", "@xml/app_locales")
    tree.write(manifest, encoding="utf-8")
