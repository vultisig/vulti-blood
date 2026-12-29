#!/usr/bin/env python3
"""Verify packaged app language choices without signing or installing."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

shell = Path(__file__).resolve().parents[1]
bt = Path(os.environ["ANDROID_HOME"]) / "build-tools" / os.getenv("BUILD_TOOLS_VERSION", "36.0.0")
pf = Path(os.environ["ANDROID_HOME"]) / "platforms/android-36/android.jar"
tool = bt / "aapt2"
full = ["en", "de", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR", "zh-Hans"]


def check(tags):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        words = work / "words"
        words.mkdir()
        for lang in tags:
            (words / f"{lang}.json").write_text(json.dumps({"Sample": lang}))
        (words / "sv.json").write_text('{"Sample":"Unsupported"}')
        (words / "fr-CA.json").write_text('{}')
        if "es" not in tags:
            (words / "es.json").write_text('{}')
        subprocess.run([sys.executable, shell / "locales.py", words, work], check=True)
        res = work / "localized"
        out = work / "resources.ap_"
        subprocess.run([tool, "compile", "--dir", res / "res", "-o", work / "res.zip"], check=True)
        subprocess.run([tool, "link", "-o", out, "-I", pf, "--manifest", res / "AndroidManifest.xml", work / "res.zip"], check=True)

        def dump(path):
            return subprocess.check_output([tool, "dump", "xmltree", "--file", path, out], text=True)

        manifest = dump("AndroidManifest.xml")
        assert ("localeConfig" in manifest) == (len(tags) > 1)
        if len(tags) > 1:
            choices = re.findall(r':name\([^\n]+?="([^"]+)"', dump("res/xml/app_locales.xml"))
            assert choices == tags, choices
        assert (work / "assets/words/en.json").read_bytes() == (words / "en.json").read_bytes()
        expected = work / "expected.pack"
        subprocess.run([sys.executable, shell.parents[1] / "blood/i18n/pack.py", words, expected], check=True)
        assert expected.read_bytes() == (work / "assets/words.pack").read_bytes()
        print(f"Verified {len(tags)} supported table(s), resources and manifest {out.stat().st_size} bytes")


for tags in (["en"], ["en", "de", "pt-BR", "zh-Hans"], full):
    check(tags)
