#!/usr/bin/env python3
"""place.py      does release/check.py see what a build in the released app's place (REPLACES_RELEASED=yes) tells a person? It may say neither "test vault" nor the other app's
name, and has to say what is true until VULTI_REVIEWED=yes: that no outside cryptographer has reviewed it. Small archives made here: no app is built."""
import os, subprocess, sys, tempfile, zipfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; bad = 0
env = {k: v for k, v in os.environ.items() if not k.startswith(("VB_", "VULTI", "REPLACES"))} | {"VULTI_ANDROID_ID": "org.vulti.app", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-"}
TRUE = b"No outside cryptographer has reviewed this app. "
SAYS, NAMED, TEST, CAPITAL = "does not say: No outside cryptographer", "'Vulti Blood'", "'test vault'", "'Test vault'"


def go(what, text, want, place=True, reviewed=False, notices=TRUE):
    """`want`: the faults that have to be told, of the four; the others may not."""
    global bad
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "app.zip"
        with zipfile.ZipFile(p, "w") as z: z.writestr("assets/THIRD-PARTY-NOTICES.md", b"# Third-party notices\n\n" + notices + b"x" * 1200); z.writestr("lib/libapp.so", b"\x7fELF\0" + text + b"\0")
        r = subprocess.run([sys.executable, str(root / "release/check.py"), "android", str(p)], capture_output=True, text=True, env=env | ({"REPLACES_RELEASED": "yes"} if place else {}) | ({"VULTI_REVIEWED": "yes"} if reviewed else {})); out = r.stdout + r.stderr
    got = {x for x in (SAYS, NAMED, TEST, CAPITAL) if x in out}; ok = got == set(want) and ("files," in out) and (r.returncode == 1 or not want); bad += not ok
    print(f"{'ok   ' if ok else 'WRONG'} {what}" + ("" if ok else f": told {sorted(got)}\n{out[-700:]}"))


go("in the released app's place, with what is true", b"Vulti", ())
go("without it", b"Vulti", (SAYS,), notices=b"")
go("with the words of before", b"Vulti", (SAYS,), notices=b"This app is an experiment: unaudited. ")
go("the other app's name", b"Vulti Blood", (NAMED,)); go("the same in two bytes each", "Vulti Blood".encode("utf-16-le"), (NAMED,))
go("for test vaults", b"an experiment, for test vaults", (TEST,)); go("the watch's words", b"An experiment. Test vaults only.", (CAPITAL,)); go("the same in two bytes each", "Test vaults only.".encode("utf-16-le"), (CAPITAL,))
go("reviewed, and it says nothing more", b"Vulti", (), reviewed=True, notices=b""); go("reviewed, and for test vaults still", b"for test vaults", (TEST,), reviewed=True, notices=b"")
go("an app beside the released one may say all of it", b"Vulti Blood, for test vaults. Test vaults only.", (), place=False, notices=b"")
# An app's folder, and one of entitlements beside it, which is no app.
for what, name, notices, want in (("an app's folder", "Vulti.app", TRUE, False), ("the same without it", "Vulti.app", b"", True), ("a folder that holds an app", "x/Vulti.app", b"", True), ("a folder of entitlements", None, b"", False)):
    with tempfile.TemporaryDirectory() as d:
        top = Path(d) / (name or "sign").split("/")[0]; at = Path(d) / (name or "sign"); at.mkdir(parents=True); (at / "a.entitlements").write_text("<plist/>")
        if name: (at / "THIRD-PARTY-NOTICES.md").write_bytes(notices + b"x" * 1200)
        out = subprocess.run([sys.executable, str(root / "release/check.py"), "ios", str(top)], capture_output=True, text=True, env=env | {"REPLACES_RELEASED": "yes", "VULTI_TEAM": "5BP27CHH4Y"}).stdout; ok = (SAYS in out) == want and "files," in out; bad += not ok; print(f"{'ok   ' if ok else 'WRONG'} {what}" + ("" if ok else "\n" + out[-500:]))
# The two words are one: what the notices say, and what the check looks for.
sys.path.insert(0, str(root / "release")); sys.path.insert(0, str(root / "checks/notices"))
import check, parts
same = parts.UNREAD.encode() == check.UNREAD + b" " and parts.UNREAD in (root / "THIRD-PARTY-NOTICES.md").read_text("utf-8") and parts.UNREAD in (root / "blood/ui_app/core/components.blood").read_text("utf-8")
said = subprocess.run([sys.executable, str(root / "wear/said.py"), "--words", "unread"], capture_output=True).stdout.strip() == check.UNREAD
for what, ok in (("the page, the notices, parts.py and check.py have one sentence", same), ("and the watch's pages", said)): bad += not ok; print(f"{'ok   ' if ok else 'WRONG'} {what}")
print(f"{bad} wrong"); sys.exit(bad > 0)
