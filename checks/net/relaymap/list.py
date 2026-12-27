"""The relay map built into the library beside the one that is in force: list.py [FILE]. Without FILE it reads https://tailcat.dev/derpmap.json, once. `--write` puts it in."""
import datetime
import hashlib
import json
import pathlib
import re
import sys
import urllib.request

at = pathlib.Path(__file__).resolve().parents[3] / "blood/net/relaymap/builtin.blood"
text = at.read_text()
mine = json.loads(json.loads(re.search(r'BUILT_IN: str = (".*")$', text, re.M)[1]))
files = [x for x in sys.argv[1:] if not x.startswith("--")]
raw = open(files[0], "rb").read() if files else urllib.request.urlopen("https://tailcat.dev/derpmap.json", timeout=20).read()
new = json.loads(raw)
print(f"built in: {len(mine['Regions'])} regions, of {re.search(r'as it was on ([0-9-]+)', text)[1]}; now {len(new['Regions'])}: {'the same' if mine == new else 'ANOTHER'}")
for k in sorted(set(mine["Regions"]) | set(new["Regions"])):
    if mine["Regions"].get(k) != new["Regions"].get(k):
        print(f"  {k}: {'new' if k not in mine['Regions'] else 'gone' if k not in new['Regions'] else 'changed'}")
if "--write" in sys.argv:
    assert new.get("Regions") and len(raw) < 65536
    text = re.sub(r'(BUILT_IN: str = )".*"', lambda m: m[1] + json.dumps(json.dumps(new, separators=(",", ":"))), text)
    text = re.sub(r"as it was on [0-9-]+", f"as it was on {datetime.date.today()}", text)
    text = re.sub(r"\d+ bytes, SHA-256 [0-9a-f]{64}", f"{len(raw)} bytes, SHA-256 {hashlib.sha256(raw).hexdigest()}", text)
    at.write_text(text)
sys.exit(mine != new and "--write" not in sys.argv)
