"""Verify BloodView's dynamically named Android symbols in the linked resources."""
from pathlib import Path
import re
import runpy
import subprocess
import sys
import xml.etree.ElementTree as xml

shell = Path(__file__).resolve().parents[1]
catalog = runpy.run_path(str(shell / "symbols.py"))["catalog"]
android = "{http://schemas.android.com/apk/res/android}"


def verify(aapt, package):
    def dump(*args):
        return subprocess.check_output([aapt, "dump", *args, package], text=True)

    # BloodView calls getIdentifier("symbol_" + name.replace('.', '_'), ...).
    names = ["symbol_" + name.replace(".", "_") for name, _, _ in catalog()]
    if not names or len(set(names)) != len(names):
        raise SystemExit("Empty or duplicate Android symbol names")
    linked = set(re.findall(r"resource 0x[\da-f]+ drawable/(symbol_\w+)", dump("resources")))
    if linked != set(names):
        raise SystemExit(f"Android symbol table mismatch: {sorted(linked ^ set(names))}")
    for name in sorted(names):
        path = f"res/drawable/{name}.xml"
        expected = [p.get(android + "pathData", "") for p in xml.parse(shell / path).findall("path")]
        compiled = dump("xmltree", "--file", path)
        actual = re.findall(r':pathData\(0x[\da-f]+\)="([^"]*)"', compiled)
        if not actual or actual != expected or any(not p.strip() for p in actual):
            raise SystemExit(f"Android symbol path mismatch: {name}")
    print(f"Verified {len(names)} Android symbol names and compiled paths")


if __name__ == "__main__":
    verify(*sys.argv[1:])
