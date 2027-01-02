"""Long lists, photos, notes, codes from pictures and files, drops and keys, on the running Linux app: each line names its row of reports/linux/released-rows.tsv.
  SEGNO=FOLDER /usr/bin/python3.12 more.py INSTALLED VAULT [x11|wayland] [scene ...]     VAULT: the folder of vault.py, of which a copy is used. SEGNO: where the package segno 1.6.1 lies,
  which draws the QR codes. Test words alone, no network. Files are dropped on X11 alone."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.append(os.environ["SEGNO"]); 
from daily import *
os.makedirs(W + "/bin"); open(W + "/bin/xdg-open", "w").write(f'#!/bin/sh\necho "$1" > {W}/opened\n'); os.chmod(W + "/bin/xdg-open", 0o755); d.env["PATH"] = W + "/bin:" + os.environ["PATH"]   # In the browser's place.
import base64, hashlib, hmac, json, struct, urllib.parse, daily, segno
from PIL import ImageDraw
SCENES = []; SECRET = "JBSWY3DPEHPK3PXP"
def scene(f): SCENES.append(f); return f
def totp(raw, t): h = hmac.new(raw, struct.pack(">Q", int(t) // 30), hashlib.sha1).digest(); o = h[-1] & 15; return f"{(struct.unpack('>I', h[o:o + 4])[0] & 0x7fffffff) % 1000000:06d}"
def right_code(secret=SECRET): raw = base64.b32decode(secret); return text("One-time code").replace(" ", "") in {totp(raw, time.time()), totp(raw, time.time() - 2)}
def qr_file(n, words): p = f"{O}/{n}.png"; segno.make(words, error="m", micro=False).save(p, scale=8, border=4); return p
def picture(n, color, size=(900, 560)): p = f"{O}/{n}.png"; i = Image.new("RGB", size, color); ImageDraw.Draw(i).text((60, 60), n, fill="black"); i.save(p); return p
def colour(c, of=None):
    """How much of the screen has that colour."""
    i = Image.open(d.look(of)).convert("RGB"); i.thumbnail((400, 600)); q = list(i.getdata()); return sum(all(abs(a - b) < 12 for a, b in zip(x, c)) for x in q) / len(q)
def moved(b, size):
    """One protobuf field of bytes."""
    return bytes([b << 3 | 2, len(size)]) + size
def transfer(items, n, of):
    body = b"".join(moved(1, moved(1, base64.b32decode(s)) + moved(2, a.encode()) + moved(3, i.encode()) + b"\x20\x01\x28\x01\x30\x02") for i, a, s in items) + bytes([0x10, 1, 0x18, of, 0x20, n, 0x28, 77]); return "otpauth-migration://offline?data=" + urllib.parse.quote(base64.b64encode(body).decode())

def seek(f, turns=40):
    """The first name for which `f` holds, with the list scrolled until it stands clear of the foot: what is far out of sight is not in the reader's tree."""
    for _ in range(turns):
        n = d.tree(); w = next(x["box"] for x in n if x["role"] == "frame"); hit = [x for x in n if x["name"] and f(x["name"])]
        if hit and hit[0]["box"][1] + hit[0]["box"][3] < w[1] + w[3] - 80: return hit[0]["name"]
        d.wheel(w[0] + w[2] // 2, w[1] + w[3] // 2, 5)
    return hit[0]["name"] if hit else None
def search(q): d.tap("Search"); d.key("ctrl+a"); d.type(q); time.sleep(.6)
def all_again():
    if d.there("Clear", None, .3): d.tap("Clear"); time.sleep(.3)
    if d.there("Cancel", None, .3): d.tap("Cancel"); time.sleep(.3)

@scene
def long():
    f = O + "/in.csv"; L = ["name,url,username,password,note"] + [f"{c}site{i},https://{c}site{i}.example,u{i},pw-{c}{i}-x!," for c in "abcdefghijklmnopq" for i in (0, 1)] + [f"multi,https://multi.example,user{i},pw-m{i}," for i in range(3)]
    ok(44, "a short list has no letters to choose", not has("All, ", .3)); open(f, "w").write("\n".join(L[:35]) + "\n" + "\n".join(L[35:]) + "\n"); d.files(f); d.tap("Add"); d.tap("Import Passwords…", role="menu item"); d.tap("Import", t=20); says("Imported 37 logins", 20); d.tap("Done"); home()
    ok(44, "38 logins are 36 rows: no letters yet", not has("All, ", .5) and says("A") and says("B")); login("www.rowan.example", "ro", "pw r"); home(); login("www.sorrel.example", "so", "pw s"); home(); login("www.tansy.example", "ta", "pw t"); home(); login("www.ulmus.example", "ul", "pw u"); home()
    ok(44, "with 40 rows a letter each, and how many", has("All, 40", 4) and says("A, 3") and says("M, 3") and not has("Z, ", .1)); d.tap("M, 3"); time.sleep(.6); ok(44, "a letter shows its own alone", row("msite0.example") and row("msite1.example") and "asite0.example, u0" not in names()[names().index("M"):])
    hit = seek(lambda x: x.startswith("multi.example") and ", user" not in x) or [x for x in names() if x.startswith("multi")][:1]; ok(51, "three accounts of a site in one row", isinstance(hit, str) and "3" in hit, hit)
    if isinstance(hit, str): d.tap(hit); time.sleep(.7); n = names(); ok(51, "its page has the three", all(any(f"user{i}" in x for x in n) for i in range(3)), n); pick(next(x for x in n if "user1" in x)); time.sleep(.5); ok(51, "and each its own", says("user1") and says("Copy password")); 
@scene
def groups():
    for s, l in (("asite0", "Work"), ("bsite0", "Work"), ("csite0", "Home")): search(s); d.tap(row(s + ".example")); d.tap("Edit"); choose("Label", l); d.tap("Save"); time.sleep(.8); d.tap("Back"); all_again()
    choose("Sort", "Label"); time.sleep(.5); n = names(); ok(52, "a heading for each label, and how many", all(any(x.startswith(h) for x in n) for h in ("Work, 2", "Home, 1", "No label, ")), n)
    ok(52, "the logins under theirs", order("asite0.example", "bsite0.example", "csite0.example")); pick("Work, 2"); time.sleep(.6); ok(52, "folded: its logins are out of sight, the others stay", not row("asite0.example", .4) and row("csite0.example")); home(); lock(); unlock(); print("      after another unlock folded:", not row("asite0.example", 1))
    if not row("asite0.example", .3): pick("Work, 2"); time.sleep(.6)
    ok(52, "and opened again", row("asite0.example")); choose("Sort", "Name")
@scene
def photos():
    add("ID"); front, back = picture("front", "#3366cc"), picture("back", "#33aa55"); d.files(front); d.tap("Scan ID"); ok(98, "a picture that no words are read from stays as a photo", has("Couldn't read the ID") and says("Remove photo")); d.files(back); d.tap("Scan ID"); d.wait(lambda: names().count("Remove photo") == 2, "the second"); ok(98, "a second", True)
    for n, c in (("three", "#cc9933"), ("four", "#9933cc")): d.files(picture(n, c)); d.tap("Scan ID"); time.sleep(1.5)
    ok(98, "four", names().count("Remove photo") == 4); more = d.there("Scan ID", None, .3); 
    if more and "sensitive" in more["states"]: d.files(picture("five", "#333333")); d.tap("Scan ID"); time.sleep(1.5)
    ok(98, "and no more than four", names().count("Remove photo") == 4); d.tap("Remove photo"); time.sleep(.5); ok(98, "one taken out", names().count("Remove photo") == 3); d.tap("Name"); d.type("Ada Test"); d.tap("Save"); time.sleep(1.5); n = names(); ok(98, "on its page", n.count("Ada photo") == 3, n)
    d.tap("Ada photo"); time.sleep(1); seen = []
    def see(): seen.append(next((k for k, c in (("back", (0x33, 0xaa, 0x55)), ("three", (0xcc, 0x99, 0x33)), ("four", (0x99, 0x33, 0xcc))) if colour(c) > .1), "?"))
    see(); print("     ", names()); d.key("Right"); time.sleep(.6); see(); d.key("Right"); time.sleep(.6); see(); d.key("Left"); time.sleep(.6); see(); ok(106, "Right and Left go through them in their order", seen == ["back", "three", "four", "three"], seen)
    if d.there("Next photo", None, .5): d.tap("Next photo"); time.sleep(.6); see(); ok(106, "and the arrow", seen[-1] == "four", seen)
    d.key("Escape"); time.sleep(.6); ok(106, "Esc goes back to the item", says("Edit"))
@scene
def notes():
    p = picture("pic", "#ff0000", (300, 200)); d.tap("Files", role="radio button"); d.tap("Add"); d.tap("New Note", role="menu item"); time.sleep(.6); d.type("Reading"); d.key("Return"); d.type("see https://www.example.com/a here"); d.key("Return"); d.tap("Checklist"); d.type("buy seeds"); d.key("Return"); d.key("Return"); time.sleep(.5)
    before = d.look(O + "/n1.png"); x, y = d.find("buy"); r = 25; d.click(x - r, y); time.sleep(.8); after = d.look(O + "/n2.png"); from PIL import ImageChops
    spot = (x - r - 6, y - 6, x - r + 6, y + 6); red = lambda f: Image.open(f).convert("RGB").crop(spot).resize((1, 1), Image.BOX).getpixel((0, 0)); full = lambda c: max(c) - min(c) > 40 and sum(c) < 510; ok(109, "a box is ticked with the pointer: it is full of colour", not full(red(before)) and full(red(after)), (red(before), red(after)))
    x, y = d.see("https://www.example.com/a"); d.click(x, y); time.sleep(1.2); o = W + "/opened"; ok(109, "a link opens in the browser", os.path.exists(o) and open(o).read().split()[-1:] == ["https://www.example.com/a"], os.path.exists(o) and open(o).read())
    d.tap("Text"); d.key("ctrl+End"); d.files(p); d.tap("Picture"); time.sleep(2); ok(110, "a picture in the note", colour((255, 0, 0)) > .02, colour((255, 0, 0))); d.tap("Back"); time.sleep(1); lock(); unlock(); d.tap("Files", role="radio button"); d.tap("Reading, Secure note"); time.sleep(1.5); ok(110, "and there after another unlock", colour((255, 0, 0)) > .02); ok(109, "with the tick", full(red(d.look(O + "/n3.png"))), red(O + "/n3.png"))
@scene
def codes():
    login("www.oak.example", "olga", "pw o"); home(); search("oak"); d.tap(row("oak.example")); d.tap("Edit"); print("     ", names()); b = next((x for x in names() if x in ("Scan QR code", "Scan code", "Scan", "Scan QR", "Choose image")), None); ok(76, "a login's form takes a code from a picture", bool(b))
    if b:
        d.tap(b); d.files(picture("plain", "#ddeeff")); d.tap("Choose image"); time.sleep(2); ok(76, "a picture without a code gives none", not has("Remove code", .3)); print("     ", names()); d.files(qr_file("oak", f"otpauth://totp/Oak:olga?secret={SECRET}&issuer=Oak")); d.tap("Choose image"); time.sleep(2); d.tap("Save"); time.sleep(1); ok(76, "a picture with one: the right code", right_code())
@scene
def transfers():
    A = [("Oak", "olga2", "GEZDGNBVGY3TQOJQ"), ("Pine", "pia", "MFRGGZDFMZTWQ2LK")]; B = [("Quince", "quin", "NRQW23DPNVXW4ZLU")]
    d.tap("Add"); d.tap("Import Codes…", role="menu item"); time.sleep(.6); d.tap("Scan codes"); d.files(qr_file("t1", transfer(A, 0, 2))); d.tap("Choose a picture"); time.sleep(2.5); one = names(); print("     ", one); ok(84, "the first of Google's two pictures: its codes, and that one is missing", any("2 so far" in x for x in one) and any("scan the next code" in x for x in one), one)
    d.files(qr_file("t2", transfer(B, 1, 2))); d.tap("Choose a picture"); time.sleep(2.5); print("     ", names()); d.tap("Done"); time.sleep(.8); two = names(); ok(84, "the second beside it", all(any(q in x for x in two) for q in ("Pine", "Quince")), two); taken(two)
    search("pine"); d.tap([x for x in names() if x.lower().startswith("pine")][0]); ok(84, "in the vault, and right", right_code("MFRGGZDFMZTWQ2LK"))
def taken(n, to="New login"):
    for x in ("New login", to) if any(x.startswith("Add to, ") for x in n) else ():   # Picked by hand, the one and then the other.
        if x != "New login" or "Add to, New login" not in names():
            if x not in names(): pick("Add to, ")
            d.tap(x); time.sleep(.4)
    d.tap("Import", role="push button"); time.sleep(2); print("     ", names()); d.tap("Done") if d.there("Done", None, 2) else None; home()
def from_file(name, text_, who, secret):
    f = f"{O}/{name}"; open(f, "w").write(text_); d.tap("Add"); d.tap("Import Codes…", role="menu item"); time.sleep(.5); d.files(f); d.tap("Choose an export file"); time.sleep(2); n = names(); ok(85, f"{name}: its code", any(who in x for x in n), n); taken(n, "rowan.example · ro" if who == "Rowan" else "New login"); search(who.lower()); d.tap([x for x in names() if x.lower().startswith(who.lower()) and ", " in x][-1]); ok(85, f"{name}: in the vault, and right", right_code(secret)); d.tap("Back"); all_again()
@scene
def exports():
    from_file("aegis.json", json.dumps({"version": 1, "header": {"slots": None, "params": None}, "db": {"version": 2, "entries": [{"type": "totp", "uuid": "1", "name": "rita", "issuer": "Rowan", "info": {"secret": "KRUGS4ZANFZSAYJA", "algo": "SHA1", "digits": 6, "period": 30}}]}}), "Rowan", "KRUGS4ZANFZSAYJA")
    from_file("two.2fas", json.dumps({"services": [{"name": "Spruce", "secret": "ONSWG4TFOQQGS4ZA", "otp": {"account": "sam", "issuer": "Spruce", "digits": 6, "period": 30, "algorithm": "SHA1", "tokenType": "TOTP"}}], "schemaVersion": 4}), "Spruce", "ONSWG4TFOQQGS4ZA")
    from_file("links.txt", f"otpauth://totp/Teak:tom?secret=PFSXGIDBNZSCAZDP&issuer=Teak\n", "Teak", "PFSXGIDBNZSCAZDP")
    f = O + "/sealed.json"; open(f, "w").write(json.dumps({"version": 1, "header": {"slots": [{}], "params": {}}, "db": "AAAA"})); d.tap("Add"); d.tap("Import Codes…", role="menu item"); time.sleep(.5); d.files(f); d.tap("Choose an export file"); ok(85, "an encrypted one is said to be that", has("without a password", 3) and has("ncrypted", 1)); print("     ", names())
def drag(*paths):
    """Another program's window at the left edge, its files dragged into the app's."""
    g = d.start("/usr/bin/python3.12", os.path.dirname(os.path.abspath(__file__)) + "/gtk_drag.py", *["file://" + urllib.parse.quote(p) for p in paths]); time.sleep(1.5); d.run("wmctrl", "-r", "dragsource", "-e", "0,0,0,160,150"); time.sleep(.6)
    d.move(80, 90); d.run("xdotool", "mousedown", "1")
    for i in range(1, 6): d.move(80 + 8 * i, 90 + 5 * i); time.sleep(.06)
    for i in range(1, 9): d.move(120 + 45 * i, 115 + 45 * i); time.sleep(.08)
    time.sleep(.5); print("      over it:", [x for x in names() if "rop" in x]); d.run("xdotool", "mouseup", "1"); time.sleep(1.2); g.terminate(); g.wait()
@scene
def drops():
    if HOW != "x11": return
    f = [O + "/letter one.txt", O + "/two.txt", O + "/three.txt"]; [open(p, "w").write("words of " + p) for p in f]; d.tap("Files", role="radio button"); drag(*f[1:]); ok(104, "two files dropped on the list are in the vault", has("two", 6) and has("three", 3)); home(); lock(); drag(f[0]); n = names(); print("     ", n); ok(40, "one file dropped on the locked home opens its form", any("letter one" in x for x in n) and "Save" in n, n); d.tap("Save") if "Save" in n else None; ok(40, "saved: it waits for the unlock", has("next unlock", 8) or has("pending", 2))
    [d.key("Escape") for _ in (1, )]; home_locked(); drag(picture("gate", "#aabbcc"), picture("fence", "#bbccaa")); ok(40, "several are saved at once", has("pending", 5) or has("next unlock", 2)); print("     ", names()); unlock(); d.tap("Files", role="radio button"); n = names(); ok(40, "all of them are in the vault after it", all(any(q in x for x in n) for q in ("letter one", "gate", "fence")), n)
def home_locked():
    for _ in range(5):
        if d.there("Get", None, .5) and d.there("Unlock", None, .2): return
        b = next((x for x in ("Done", "Clear", "Cancel", "Back") if d.there(x, None, .2)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.5)
@scene
def keys():
    add("Login"); d.tap("Site"); d.type("www.key.example"); d.key("Tab"); d.type("kay"); d.key("Tab"); d.type("pw kay 1"); d.key("Return"); time.sleep(1.2); ok(221, "Return saves the form", row("key.example", 4) or says("Copy password", 1)); home(); add("Login"); d.key("Escape"); time.sleep(.6); ok(221, "Esc cancels an empty one", says("Lock", 2) and not d.there("Save", None, .3))
    if HOW == "x11":
        w = d.run("xdotool", "search", "--name", "^Vulti$").stdout.split()[-1]; h = d.run("xprop", "-id", w, "WM_NORMAL_HINTS").stdout; ok(220, "the window's least size is said to the desktop", "minimum size: 460 by 5" in h or "minimum size: 460 by 6" in h, h); d.run("xdotool", "windowsize", w, "300", "300"); time.sleep(1); g = d.run("xdotool", "getwindowgeometry", w).stdout; print("     ", g.split("Geometry:")[-1].strip())
if __name__ == "__main__":
    a = start(); unlock()
    for f in SCENES:
        if ONLY and f.__name__ not in ONLY: continue
        print("--", f.__name__, flush=True)
        try: f()
        except Exception as e: d.look(f"/tmp/more-{f.__name__}.png"); ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], names()))
        try: home(); all_again()
        except Exception as e: print("home:", repr(e)[:200])
    a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}; rows {sorted({r for r, _ in done if r != '-'})}"); sys.exit(daily.bad > 0)
