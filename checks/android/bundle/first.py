"""first.py PACKAGE     a person's first day with the app, by what the screen says: a new vault with a picture key, both copies kept, the key checked, a login, lock, unlock
with the key, lock, Get. Android's own PIN prompt is answered by first.sh. Each step is printed with its second; the first that fails prints the screen and ends it with 1."""
import html, os, re, subprocess, sys, time

P, t0 = sys.argv[1], time.time()
ADB = [os.environ["ADB"], "-s", os.environ["ANDROID_SERIAL"]]


def sh(line): return subprocess.run(ADB + ["shell", line], capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout
def say(s): print(f"{time.time() - t0:6.0f} {s}", flush=True)


def screen():
    """(what it says, its kind, the middle, on) of each element; of Android's own pages too."""
    x = sh("rm -f /sdcard/w.xml; uiautomator dump /sdcard/w.xml > /dev/null 2>&1; cat /sdcard/w.xml"); all_ = []
    for n in re.findall(r"<node [^>]*>", x):
        g = lambda k: html.unescape((re.search(rf' {k}="([^"]*)"', n) or ["", ""])[1])
        b = list(map(int, re.findall(r"\d+", g("bounds")))) or [0] * 4
        if b[2] > b[0] and b[3] > b[1]:
            for w in dict.fromkeys(filter(None, (g("content-desc"), g("text")))): all_.append((w, g("class").split(".")[-1], ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2), g("enabled") == "true"))
    return all_


def fail(why):
    say("FAILED: " + why)
    for w, k, at, on in screen(): print(f"    {k} | {w}{'' if on else ' (off)'} at {at}")
    print("    in front: " + sh("dumpsys window | grep mCurrentFocus | tail -1").strip()); sys.exit(1)


def find(words, wait=90, down=False):
    """The first element that is on and whose words match one of these whole; `down`: the page is moved up now and then."""
    end, turn = time.time() + wait, 0
    while time.time() < end:
        s = screen()
        for p in words:
            for w, k, at, on in sorted(s, key=lambda n: n[1] in ("TextView", "View")):
                if on and re.fullmatch(p, w): return w, at
        # A help card of the app's over the page, which comes by itself once: read, and gone.
        card = [at for w, k, at, on in s if w == "Got it" and on]
        if card: sh(f"input tap {card[0][0]} {card[0][1]}"); say("tap Got it, of " + s[0][0]); time.sleep(2); continue
        turn += 1
        if down and turn % 3 == 0: sh("input swipe 360 1150 360 650 300" if turn % 6 else "input swipe 360 650 360 1150 300")
        time.sleep(1)
    fail(f"none of {words} after {wait} s")


def tap(*words, wait=90, down=False):
    w, (x, y) = find(words, wait, down); sh(f"input tap {x} {y}"); say(f"tap {w}"); time.sleep(2); return w


def see(*words, wait=90):
    w, _ = find(words, wait); say(f"see {w}"); return w


def field(name, value):
    _, (x, y) = find([name]); sh(f"input tap {x} {y}"); time.sleep(1); sh(f"input text '{value.replace(' ', '%s')}'"); say(f"field {name}"); time.sleep(1)


def gone(word, wait=120):
    end = time.time() + wait
    while time.time() < end:
        s = screen()
        if s and not any(w == word for w, *_ in s): return say(f"gone {word}")
        time.sleep(1)
    fail(f"{word} is still there after {wait} s")


def keep():
    """Android's own "where to": its SAVE, in Downloads where it opens in a place that takes nothing."""
    time.sleep(3)
    for w, _, (x, y), on in screen():
        if re.fullmatch("(?i)save", w) and not on: tap("Show roots"); tap("Downloads"); break
    tap("(?i)save", wait=60); time.sleep(4)


PICTURE = r"Photo taken .*|.*\.(jpe?g|png)|.*\.(jpe?g|png), .*"
def choose(wait):
    """The kept picture in Android's own chooser, whichever it shows; then the app's page is waited for by the caller."""
    tap("Choose your key", "Choose picture", "Choose image", "Upload a picture", down=True); tap(PICTURE, wait=90)
    for w, _, (x, y), on in screen():
        if on and re.fullmatch(r"(?i)(add|done|open|select)( \(1\))?", w): sh(f"input tap {x} {y}"); say(f"tap {w}"); break


sh(f"am start -W -n {P}/com.vulti.blood.Main")
see("Continue", wait=180)
for _ in range(3):
    if tap("Add vault", "Continue") == "Add vault": break
    time.sleep(6)
else: tap("Add vault")
tap(r"This device and a picture key.*"); tap("Continue"); field("Vault name", "first test vault"); field("Vault name again", "first test vault"); tap("Create vault")
see("Upload a picture", wait=240); tap("Mountain lake picture 1"); say("the key is being hidden in the picture")
see("Save image", wait=1200); tap("Save image"); time.sleep(6); tap("Save to Files"); keep(); tap("Next", wait=60, down=True)
say("the copy is being read"); choose(1200)
see("Save a backup.*", wait=1200); say("the key opens it"); tap("Save a backup.*", down=True); keep(); tap("Not now", wait=180, down=True); see("Add", wait=300)
say("THE VAULT IS MADE, ITS KEY CHECKED")
tap("Add"); tap("Login"); field("Site", "one"); field("Username", "zoe"); field("Password", "Testpass123"); tap("Save", down=True); gone("Username"); see(r"one(\b.*)?", wait=120); say("THE LOGIN IS SAVED")
tap("Lock", wait=300); tap("Unlock"); choose(1200); find(["Vault name"], 1200); field("Vault name", "first test vault"); tap("Open"); gone("Vault name", 600); see(r"one(\b.*)?", wait=300); say("UNLOCKED WITH ITS KEY, THE LOGIN IS THERE")
tap("Lock", wait=300); field("Site, App or File", "one"); tap("Get"); see(r"zoe(\b.*)?", wait=120); say("GET SHOWS IT")
