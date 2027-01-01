#!/usr/bin/env python3
"""left.py SERIAL PACKAGE WORK mark | look [--broken] | dump NAME | take | memory NAME...      what the built watch app leaves outside its memory: files, logs, crash reports, pictures of its screen.

For a rooted emulator with a DEBUGGABLE build (WEAR_FOR_EMULATOR) that helps a TEST vault. `mark` before the vault is made: from then on every file under
/data that is new or changed is looked at. `look` takes the test vault's share, part key and code pieces from the running app as needles, ends the app in four ways that write a report (a native fault, an exception, a frozen main thread, a bug report), and searches
the files, every log buffer and the reports for any 8 bytes in a row of a secret, raw, in hex, in base64 and in the words of a memory dump.
Nothing secret is printed: names, lengths and places only. --broken: a secret is put into a log, a file and a dump by hand first; each must be found.
Ends with 1 when something is found (with --broken: when something is not).

`dump NAME` keeps the running app's memory in WORK. `take` takes the needles from the running app and keeps them there (only an app without wear/kept.patch
has them as text: put one over the other, `install -r`, it reads the same store); `look` uses kept ones. `memory NAME...` counts them in the dumps."""
import base64, json, os, re, subprocess, sys, time      # and numpy
serial, pkg, work, what, *more = sys.argv[1:]
adb = [os.environ.get("ADB", "adb"), "-s", serial]; os.makedirs(work, exist_ok=True)
def sh(c, t=600): return subprocess.run(adb + ["shell", c], capture_output=True, timeout=t).stdout
def out(c, t=1800): return subprocess.run(adb + ["exec-out", c], capture_output=True, timeout=t).stdout
text = lambda b: b.decode("utf-8", "replace").replace("\r", "")
pid = lambda: text(sh(f"pidof {pkg}")).strip().split(" ")[0]
if what == "mark":
    sh("logcat -b all -c; rm -f /data/misc/logd/logcat* /data/tombstones/* /data/system/dropbox/* /data/anr/*; touch /data/local/tmp/mark"); print("marked"); sys.exit()

kept = os.path.join(work, "needles"); import pickle
def read_memory():
    # To the front again: it reads its states then.
    sh("input keyevent KEYCODE_HOME"); time.sleep(4); again(); p = pid(); assert p, "the app does not run"
    spans = [(int(a, 16), int(b, 16)) for a, b, n in re.findall(r"^([0-9a-f]+)-([0-9a-f]+) rw\S+ \S+ \S+ \S+\s*(.*)$", text(sh(f"cat /proc/{p}/maps")), re.M) if "dalvik" in n or "scudo" in n or "malloc" in n or "stack" in n or n == ""]
    # One script there for all of them: an adb call for each takes a quarter of an hour.
    subprocess.run(adb + ["shell", "cat > /data/local/tmp/read.sh"], input="".join(f"dd if=/proc/{p}/mem bs=65536 iflag=skip_bytes,count_bytes skip={a} count={b - a} 2>/dev/null\n" for a, b in spans if b - a <= 1 << 30).encode())
    m = out("sh /data/local/tmp/read.sh"); sh("rm /data/local/tmp/read.sh"); return m
comp = f"{pkg}/com.vulti.watch.WatchActivity"
def again(): sh(f"input keyevent KEYCODE_WAKEUP; am start -W -n {comp}"); time.sleep(12)
if what == "dump":
    m = read_memory(); open(os.path.join(work, more[0] + ".memory"), "wb").write(m); print(f"{more[0]}: {len(m):,} bytes"); sys.exit()

# ---- the needles
have = what == "memory" or (what == "look" and os.path.exists(kept)); memory = b"" if have else read_memory()
print(f"the app's memory: {len(memory):,} bytes read")
secret = {}      # name -> bytes
def take(name, raw):
    if len(raw) >= 8: secret.setdefault(name, set()).add(raw)
for kind, field in (("the share", b"share"), ("the part key", b"part_key")):
    for m in set(re.findall(rb'"' + field + rb'":"([A-Za-z0-9+/=]{40,})"', memory)):
        raw = base64.b64decode(m + b"=" * (-len(m) % 4))
        if field == b"part_key": raw = raw[:32]     # what follows is its public half
        try:
            def walk(k, v):
                if isinstance(v, dict): [walk(k + "." + n, x) for n, x in v.items()]
                elif isinstance(v, list) and v and all(isinstance(x, int) for x in v): take(kind + k, bytes(x & 255 for x in v))
                elif isinstance(v, list): [walk(k + "[]", x) for x in v]
                elif isinstance(v, str) and not re.search("verif|public|commit|vk|group", k): take(kind + k, bytes.fromhex(v) if re.fullmatch("([0-9a-fA-F]{2}){16,}", v) else v.encode())
            walk("", json.loads(raw))
        except ValueError: take(kind, raw)
        take(kind + ", its stored text", m[:-1] if field == b"share" else m[:40])
for m in set(re.findall(rb'"piece":\d+,[^{}]{0,200}|"secret":"([A-Za-z0-9+/=]{16,})"', memory)):
    if m: take("a field named secret (a code's piece; the share's own)", m)
if have: secret = pickle.load(open(kept, "rb"))
if not secret: print("no state in the app's memory: open the app, unlock with it once, and look again"); sys.exit(2)
for n, v in secret.items(): print(f"  {n}: {len(v)} of {sorted({len(x) for x in v})} bytes")
STEP = 8; windows = {}
for n, v in secret.items():
    for x in v:
        for raw, how in ((x, "raw"), (x[::-1], "raw, the other way round"), (x.hex().encode(), "hex"), (x.hex().upper().encode(), "HEX"), (base64.b64encode(x), "base64"), (b"".join(x[i:i + 4][::-1] for i in range(0, len(x) - 3, 4)), "words"), (x.decode("latin1").encode("utf-16-le"), "UTF-16")):
            w = STEP if how.startswith("raw") and not n.endswith("text") else 16      # eight letters of base64 are found in any file
            for i in range(0, len(raw) - w + 1):
                y = raw[i:i + w]
                if len(set(y)) > 3: windows.setdefault(w, {}).setdefault(y, f"{n}, {how}")
import numpy
search_heads = {w: numpy.unique(numpy.array([int.from_bytes(k[:8], "little") for k in d], dtype="<u8")) for w, d in windows.items()}
def search(data, part=1 << 24):
    """A secret in it and where. Every offset, by its first eight bytes, then the whole window. A part at a time: the app's memory is half a gigabyte."""
    for start in range(0, max(1, len(data)), part):
        piece = data[start:start + part + 32]
        for w, d in windows.items():
            for o in range(8):
                n = (len(piece) - o) // 8
                if n <= 0: continue
                v = numpy.frombuffer(piece, dtype="<u8", count=n, offset=o)
                for i in numpy.nonzero(numpy.isin(v, search_heads[w]))[0]:
                    at = o + 8 * int(i)
                    if piece[at:at + w] in d: return d[piece[at:at + w]], start + at
    return None
def dumped(t):
    """The bytes of a tombstone's memory words and registers, as they lay in memory (little endian)."""
    b = bytearray()
    for line in t.splitlines():
        m = re.match(rb"\s+[0-9a-f]{8,16} ((?:[0-9a-f]{16} ?)+)", line)
        if m: b += b"".join(bytes.fromhex(x.decode())[::-1] for x in m[1].split())
        else: b += b"".join(b"\0" + bytes.fromhex(x.decode())[::-1] for x in re.findall(rb"\b[xw]\d+\s+([0-9a-f]{16})\b", line))
    return bytes(b)
assert search(b"abc" + next(iter(next(iter(secret.values())))) + b"def"), "the search does not see what is there"
if what == "take":
    with open(os.open(kept, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "wb") as f: pickle.dump(secret, f)
    print("kept"); sys.exit()
if what == "memory":
    for name in more:
        data = open(os.path.join(work, name + ".memory"), "rb").read(); hits = []
        for start in range(0, len(data), 1 << 24):
            piece = data[start:start + (1 << 24) + 32]
            for w, d in windows.items():
                for o in range(8):
                    v = numpy.frombuffer(piece, dtype="<u8", count=(len(piece) - o) // 8, offset=o)
                    for i in numpy.nonzero(numpy.isin(v, search_heads[w]))[0]:
                        at = o + 8 * int(i)
                        if piece[at:at + w] in d: hits.append((start + at, d[piece[at:at + w]]))
        seen = {}; last = -99
        for at, what_ in sorted(set(hits)):      # a place once, however many windows of it match
            if at - last > 32: seen[what_] = seen.get(what_, 0) + 1
            last = at
        print(f"{name}: {len(data):,} bytes, {sum(seen.values())} places: {seen or 'nothing'}")
    sys.exit()
if not have: print(f"the search finds its needles where they were taken from: {'yes' if search(memory) else 'NO'}"); del memory

if "--broken" in more:
    x = max((y for v in secret.values() for y in v), key=len)[-24:]; h = x.hex()
    subprocess.run(adb + ["shell", f"cat > /data/data/{pkg}/files-broken"], input=b"zz" + x)
    sh(f"log -t broken {h}; mkdir -p /data/tombstones; echo '    0000007000000000 {x[:8][::-1].hex()} {x[8:16][::-1].hex()}  ........' > /data/tombstones/tombstone_broken")

# ---- the four ends, each written down by the system
sh("setprop debug.debuggerd.wait_for_debugger false")
for name, c in (("a frozen main thread (its trace)", "kill -3 {}"), ("a native fault", "kill -11 {}"), ("an exception", f"am crash {pkg}"), ("a bug report's part of it", "true")):
    q = pid()
    if not q: again(); q = pid()
    sh(c.format(q)); time.sleep(15); print(f"ended by {name}: {'still there' if pid() == q else 'gone'}")
again()
reports = sh(f"dumpsys activity {comp}; dumpsys package {pkg}; dumpsys meminfo {pkg}; dumpsys activity recents; dumpsys notification; dumpsys jobscheduler | tail -200; dumpsys bluetooth_manager", 900)

# ---- what is outside
found = []; looked = 0; size = 0; listed = []
def see(place, data):
    global looked, size
    looked += 1; size += len(data)
    for d in (data, dumped(data) if b"memory near" in data or b"tombstone" in place.encode() else b""):
        f = search(d)
        if f: found.append((place, *f)); print(f"FOUND {f[0]} in {place} at {f[1]}"); return
for buf in ("main", "system", "crash", "events", "radio", "kernel"): see(f"logcat -b {buf}", out(f"logcat -d -b {buf}"))
see("dumpsys", reports)
files = [f for f in text(sh("find /data -xdev -type f -newer /data/local/tmp/mark 2>/dev/null; ls /data/tombstones/* /data/system/dropbox/* /data/anr/* 2>/dev/null")).splitlines() if f]
files = sorted(set(files) | set(text(sh(f"find /data/data/{pkg}/ /data/user_de/0/{pkg}/ -type f")).splitlines()))
import io, tarfile
subprocess.run(adb + ["shell", "cat > /data/local/tmp/list"], input="\n".join(files).encode())
got = {"/" + m.name.lstrip("/"): t.extractfile(m).read() for t in [tarfile.open(fileobj=io.BytesIO(out("tar -cf - -T /data/local/tmp/list 2>/dev/null")), ignore_zeros=True)] for m in t if m.isfile()}
print(f"files new or changed since the mark: {len(files)}, read: {len(got)}")
for f, d in got.items():
    if f.endswith(".gz"):
        import zlib
        try: d = zlib.decompress(d, 31)
        except zlib.error: pass
    see(f, d)
    if pkg in f or re.search("tombstone|dropbox|anr", f): listed.append(f"  {f}: {len(d):,} bytes")
print("the app's own files, and the reports:"); print("\n".join(listed))
said = [l for l in text(out("logcat -d -b main")).splitlines() if re.search(r" Vulti *:", l)]
print(f"its own lines in the log: {len(said)}, kinds: {sorted({re.sub('[-0-9]+', 'N', l.split(' Vulti')[1].split(': ', 1)[-1])[:60] for l in said})}")
print(f"looked at {looked} places, {size:,} bytes; {len(found)} found")
if "--broken" in more:
    seen = [any(k in p for p, *_ in found) for k in ("logcat", "files-broken", "tombstone_broken")]; sh(f"rm -f /data/data/{pkg}/files-broken /data/tombstones/tombstone_broken; logcat -b all -c"); print("broken copies seen:", seen); sys.exit(0 if all(seen) else 1)
sys.exit(1 if found else 0)
