#!/usr/bin/env python3
"""Drives the app on an emulator as a person with a screen reader would: by what the screen says.

    walk.py [-p PACKAGE] [-d DEVICE] [--shots FOLDER] SCRIPT | -      one step a line, `#` begins a remark

    tap TEXT            presses the first enabled element of that text; `tap TEXT ~2` the second
    tap TEX*            one whose text begins so
    hold TEXT           presses it for 700 ms
    at X Y              presses there, for what is not the app's own (Android's choosers)
    field TEXT = VALUE  puts the keys into a field, empties it and types (letters, digits and space; nothing secret but test data)
    see TEXT            waits up to 60 s until an element says it; `see TEXT 200` up to 200 s
    not TEXT            it is not there
    has PART            an element's text contains it
    keys CODE...        `adb shell input keyevent`
    back | home | open | stop
    shell LINE          on the device; fails with it
    wait SECONDS
    list                says what is on the screen
    shot NAME

Ends with the count of what was asked and seen; the first step that fails ends it with 1, and says what the screen had. The app must be a test build with a
test vault, and its folder must hold `local-only`, or it asks the public relays: `open` looks for that and refuses.
"""
import argparse, os, re, subprocess, sys, time, html

ap = argparse.ArgumentParser()
ap.add_argument("-p", default="com.vulti.blood.test")
ap.add_argument("-d", default=os.environ.get("ANDROID_SERIAL", ""))
ap.add_argument("--shots", default="")
ap.add_argument("--online", action="store_true", help="another app than ours: no local-only is looked for")
ap.add_argument("--activity", default="com.vulti.blood.Main")
ap.add_argument("-v", action="store_true", help="says each step as it is done")
ap.add_argument("script")
o = ap.parse_args()
ADB = [os.environ.get("ADB", "adb")] + (["-s", o.d] if o.d else [])


def sh(line, check=True):
    r = subprocess.run(ADB + ["shell", line], capture_output=True, text=True)
    if check and r.returncode: raise SystemExit(f"{line}: {r.stdout}{r.stderr}")
    return r.stdout


class Seen:
    def __init__(s, node):
        g = lambda k: html.unescape((re.search(rf' {k}="([^"]*)"', node) or [0, ""])[1])
        s.text, s.name, s.kind, s.on, s.focused = g("text"), g("content-desc"), g("class").split(".")[-1], g("enabled") == "true", g("focused") == "true"
        s.box = tuple(map(int, re.findall(r"\d+", g("bounds")))) or (0, 0, 0, 0)
    def says(s, t): return t in (s.name, s.text) if not t.endswith("*") else s.name.startswith(t[:-1]) or s.text.startswith(t[:-1])
    def mid(s): return (s.box[0] + s.box[2]) // 2, (s.box[1] + s.box[3]) // 2


def screen():
    for _ in range(5):
        out = sh("uiautomator dump /sdcard/walk.xml >/dev/null 2>&1 && cat /sdcard/walk.xml; rm -f /sdcard/walk.xml", False)
        if "<node" in out: return [n for n in map(Seen, re.findall(r"<node [^>]*>", out)) if n.text or n.name or n.kind == "EditText"]
        time.sleep(1)
    return []


def find(t, wait=60, nth=1):
    end = time.time() + wait
    while True:
        all_ = screen()
        hit = [n for n in all_ if n.says(t)]
        # A name that stands beside what it names comes second.
        hit.sort(key=lambda n: n.kind in ("TextView", "View"))
        if len(hit) >= nth: return hit[nth - 1]
        if time.time() > end: fail(f'"{t}" is not there', all_)


def fail(why, all_=None):
    print(f"FAILED at line {line_no}: {line}\n  {why}\n  the screen:")
    for n in all_ if all_ is not None else screen(): print(f"    {n.kind} | {n.name or n.text}{'' if n.on else ' (off)'}")
    raise SystemExit(1)


def press(n, ms=0):
    x, y = n.mid()
    sh(f"input swipe {x} {y} {x} {y} {ms}" if ms else f"input tap {x} {y}")
    time.sleep(1)


done, began = 0, time.time()
for line_no, line in enumerate((sys.stdin if o.script == "-" else open(o.script)).read().splitlines(), 1):
    line = line.split("#")[0].strip()
    if not line: continue
    what, _, rest = line.partition(" ")
    rest = rest.strip()
    if what in ("tap", "hold"):
        m = re.fullmatch(r"(.*?)(?: ~(\d+))?", rest)
        n = find(m[1], nth=int(m[2] or 1))
        if not n.on: fail("it is off")
        press(n, 700 if what == "hold" else 0)
    elif what == "at": sh("input tap " + rest); time.sleep(1)
    elif what == "field":
        name, value = (x.strip() for x in rest.split("=", 1))
        if not re.fullmatch(r"[A-Za-z0-9 .@:/_-]*", value): fail("only plain letters")
        press(find(name))
        sh("input keycombination 113 29 && input keyevent 67")
        if value: sh(f"input text '{value.replace(' ', '%s')}'")
        time.sleep(1)
    elif what == "see":
        m = re.fullmatch(r"(.*?)(?: (\d+))?", rest)
        find(m[1], int(m[2] or 60))
    elif what == "not":
        all_ = screen()
        if any(n.says(rest) for n in all_): fail("it is there", all_)
    elif what == "has":
        all_ = screen()
        if not any(rest in n.name or rest in n.text for n in all_): fail("nothing says it", all_)
    elif what == "keys": sh("input keyevent " + rest); time.sleep(1)
    elif what == "back": sh("input keyevent 4"); time.sleep(1)
    elif what == "home": sh("input keyevent 3"); time.sleep(1)
    elif what == "stop": sh("am force-stop " + o.p)
    elif what == "open":
        if not o.online: sh(f"run-as {o.p} ls no_backup/local-only || ls /data/data/{o.p}/no_backup/local-only")
        sh(f"am start -n {o.p}/{o.activity} >/dev/null"); time.sleep(2)
    elif what == "shell": sh(rest)
    elif what == "wait": time.sleep(float(rest))
    elif what == "list":
        for n in screen(): print(f"  {n.kind} | {n.name or n.text}{'' if n.on else ' (off)'}{' *' if n.focused else ''}")
        continue
    elif what == "shot":
        if o.shots:
            with open(f"{o.shots}/{rest}.png", "wb") as f: f.write(subprocess.run(ADB + ["exec-out", "screencap", "-p"], capture_output=True).stdout)
        continue
    else: fail("no such step")
    done += 1
    if o.v: print(f"{time.time() - began:6.0f} {line}", flush=True)
print(f"walk: {done} steps, every one as asked")
