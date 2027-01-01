"""rows.py LOG_X64 LOG_ARM64 RUN      writes reports/windows/rows.tsv: each row of the ledger's Windows list, the tests that stand for it, and how they went on a real Windows: LOG: what runner.sh's step `tests`
said there ("file NAME WELL ALL"). Which tests stand for a row is the ledger's own word for the Mac's list (reports/ledger.tsv, the file under "Tested on Linux"), with its reservation. By hand: what the
app's own window did (by_hand.ps1, quit.ps1, looks.ps1), below. A row is never called more than that: its tests, on that processor, with what they play for the system."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parents[2]; lines = [l.rstrip("\n").split("\t") for l in open(root / "reports/ledger.tsv", encoding="utf-8")]; rows = [dict(zip(lines[0], l)) for l in lines[1:]]
def went(p): return {l.split()[1]: (int(l.split()[2]), int(l.split()[3])) for l in open(p, encoding="utf-8", errors="replace") if l.startswith("file ") and len(l.split()) == 4}
def namespace(path):
    t = (root / path).read_text(encoding="utf-8") if path.endswith("_tests.blood") and (root / path).exists() else ""; m = re.search(r"^namespace (\S+)", t, re.M); return m[1] if m else ""
# Rows of which the ledger's list names no test that runs there: these do (looked for in them by the row's own words).
MORE = {"11": "own_keys", "23": "jobs", "28": "locked", "29": "locked", "34": "locked", "171": "locked", "37": "with_me", "43": "with_me", "153": "with_me", "107": "d_note", "108": "d_note", "59": "items", "61": "items", "63": "items", "168": "adding", "109": "d_note", "110": "d_note"}
x, a = went(sys.argv[1]), went(sys.argv[2]); mac = {r["feature"]: r for r in rows if r["platform"] == "mac"}
WINDOW = {**{n: "by_hand.ps1: the installed app's own window, from the EXE and from the MSI" for n in "3 4 15 17 22 24 44 58 59 125 126 127 128 133 213".split()}, "60": "killed.py: saved 171 times and ended in each", "13": "bad_net.py", "14": "bad_net.py, from a picture of the code", "8": "bad_net.py, from a picture of the code",
    "165": "bad_net.py: tailcat by a relay on the same PC", "166": "bad_net.py", "183": "fill.sh, browsers.sh: Chrome and Edge", "193": "door.sh", "198": "agent.mjs", "149": "accounts.sh: two accounts", "211": "web.sh", "101": "pictures.sh: a PDF's page", "221": "-", "WIN-3": "pictures.sh: the reader alone",
    "46": "by_hand.ps1: both, and back", "47": "by_hand.ps1: by label and by name; the others by the app's scripts", "48": "by_hand.ps1: Wi-Fi, 2FA, passwords, all; the other kinds are not pressed",
    "65": "by_hand.ps1: one of the list's; \"Your own\" is not pressed", "73": "by_hand.ps1", "74": "by_hand.ps1: the time to guess, which changes with each choice", "214": "not in Settings since decision 97, which by_hand.ps1 looks at",
    "26": "by_hand.ps1: the second ends, the first comes to the front", "32": "by_hand.ps1: after a minute it is gone; the end of the app is not looked at",
    "WIN-4": "by_hand.ps1, x64: Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+comma; the menu bar is not looked at", "WIN-7": "by_hand.ps1: the marks that keep it out of the history and the cloud",
    "WIN-6": "by_hand.ps1: what Windows says of the window; pictures are allowed in this build"}
out, n = ["row\tfeature\ttests\tx64\tarm64\tin a window or by programs\tof the tests, by the ledger"], dict(well=0, other=0)
for r in rows:
    if r["platform"] != "windows": continue
    m = mac.get(r["feature"]); f = namespace(f"blood/ui_app/tests/{MORE[r['id']]}_tests.blood" if r["id"] in MORE else m["linux_file"] if m else "")
    says = lambda t: f"{t[f][0]} of {t[f][1]}" if f in t else "-"; well = f in x and f in a and x[f][0] == x[f][1] and a[f][0] == a[f][1]; n["well" if well else "other"] += 1
    w = WINDOW.get(r["id"], "-"); w = "the app's scripts (walk.sh)" if w == "-" and "walk.sh" in r["mac_note"] else w
    out.append("\t".join([r["id"], r["feature"], f or "-", says(x), says(a), w, (m or {}).get("linux_note", "") or "-"]))
(root / "reports/windows/rows.tsv").write_text(f"# {sys.argv[3]}. Made by checks/windows/rows.py; do not edit.\n" + "\n".join(out) + "\n", encoding="utf-8"); print(f"{n['well']} rows whose tests are all well on both processors, {n['other']} without")
