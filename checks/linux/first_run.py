"""The first run of the Linux app: what it offers of the browsers that are here, and that it comes once.
  /usr/bin/python3.12 first_run.py INSTALLED [x11|wayland]     Lines name their row of reports/linux/released-rows.tsv."""
import os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from people import One, end, ok, play, wait
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[2:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vfirst")
BIN = W + "/bin"; os.makedirs(BIN); os.environ["PATH"] = BIN + ":" + os.environ["PATH"]
for b in ("chromium", "chromium-browser", "google-chrome", "google-chrome-stable", "microsoft-edge", "microsoft-edge-stable"):
    # In the browser's place: it writes down what it was started with.
    open(f"{BIN}/{b}", "w").write(f'#!/bin/sh\necho "$(basename "$0") $*" >> {W}/started\n'); os.chmod(f"{BIN}/{b}", 0o755)
def started(): return open(W + "/started").read() if os.path.exists(W + "/started") else ""
def person(host, *browsers):
    for b in browsers: os.makedirs(f"{W}/{host}/config/{b}")
    return One(HOW, f"{W}/{host}", host, APP)
N, O, S = person("none-pc"), person("one-pc", "chromium"), person("some-pc", "chromium", "google-chrome", "microsoft-edge")
ROW = "Browser extension. Fills and saves logins in your browser."
def first():
    for d in (N, O, S): d.tap("Continue", t=25)
    ok(1, "no browser here: nothing to set up, the first page", N.says("Add vault") and not N.has("Set up this device", wait=.2)); ok(182, "a browser here: its extension is offered", O.says("Set up this device") and O.says(ROW, 1) and S.says(ROW))
    O.tap(ROW); time.sleep(1); ok(182, "one browser: the row opens its steps", O.has("Chromium")); ok(182, "with the folder to load, and the address to copy", O.has("chrome://extensions", "Load unpacked") and O.says("Copy Address", 1))
    S.tap(ROW); time.sleep(.6); ok(182, "several: each by its name", S.has("Chromium", "Chrome", "Edge")); S.tap("Chrome"); time.sleep(.8); ok(182, "and the steps of the one that was taken", S.has("Chrome"))
def once():
    for d in (O, S):
        for _ in range(4):
            if d.there("Add vault", None, .5): break
            b = next((x for x in ("Done", "Close", "Continue", "Back") if d.there(x, None, .3)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.6)
        ok(1, "then the first page", d.says("Add vault", 3))
    for d in (N, O, S): d.it.terminate(); d.it.wait()
    One.net = None
    for d in (N, O, S): d.begin(); ok(1, "the second start has no first run", d.says("Add vault", 20) and not d.has("Welcome to Vulti", wait=.3))
play([first, once], stay=(first, once)); shutil.rmtree(W, True); end()
