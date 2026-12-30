"""Looks into every block that a program over blood/net/road frees, for each secret it had: freed.py ROAD RELAY_JSON [WORD ...], under ../libtailcat/live.sh (`with`).
ROAD: build.sh with ROAD_SYMBOLS=1. A wipe that overwrites a silent copy leaves the secret in a block that is freed. Of the frames the road's own places alone count: the library's
buffers for packets are freed as they are, and what the app sends is sealed by itself before it comes here. The looking is done by the secure session's
blood/ui_secure/freed.c and freed.py. A host and a guest, by tailcat; the host is watched, then the guest. What the program around the road frees itself (`road_check`) is told apart.
Test keys, made here. Not seen: registers, stacks, blocks that are never freed, and what the C library of the system frees."""
import base64
import json
import os
import pathlib
import re
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
TOOL = HERE.parents[2] / "blood/ui_secure"
road, relay = os.path.realpath(sys.argv[1]), json.load(open(sys.argv[2]))
src = (TOOL / "freed.c").read_text()
# On a thread the stack ends sooner than the main one does.
old = "    if (top > stack_top) top = stack_top;\n"
assert src.count(old) == 1
src = src.replace(old, """    { pthread_attr_t a; void *low; size_t size; uintptr_t *end = stack_top;
      if (pthread_getattr_np(pthread_self(), &a) == 0) { if (pthread_attr_getstack(&a, &low, &size) == 0) end = (uintptr_t *)((char *)low + size); pthread_attr_destroy(&a); }
      if (top > end) top = end; }
""")
open("freed-here.c", "w").write(src)
subprocess.run(["clang", "-std=c2x", "-O2", "-shared", "-fPIC", "freed-here.c", "-o", "freed.so", "-ldl"], check=True)
FRAME = "a-frame-that-nobody-may-find-7Q"
KEY, PSK = bytes(range(0x40, 0x5f)) + b"\x41", bytes(range(0xa1, 0xc1))
FAR = bytes(range(0x21, 0x41))
KEY = bytes([KEY[0] & 248]) + KEY[1:31] + bytes([(KEY[31] & 127) | 64])
json.dump({"private_key": "privkey:" + KEY.hex(), "preshared_key": "psk:" + PSK.hex()}, open("identity", "w"))
port = relay["derp_tls_port"]
json.dump({"RegionID": 900, "RegionCode": "test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": port}]}, open("area.json", "w"))
roots = os.environ["SSL_CERT_FILE"]


class One:
    def __init__(self, name, identity, more):
        self.p = subprocess.Popen([road, name, "_vbfreed._tcp", "0", identity, "area.json", roots, "ti"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env={**os.environ, "ROAD_IROH_KEY": base64.b64encode(FAR).decode(), **more})
        self.p.stdout.readline()

    def __call__(self, line):
        self.p.stdin.write(line + "\n"), self.p.stdin.flush()
        return self.p.stdout.readline().strip()

    def end(self):
        self.p.stdin.write("end\n"), self.p.stdin.flush()
        return self.p.wait(20)


def play(host, guest):
    """Frames both ways that are read, and some that nobody takes before the end."""
    h, g = One("Mac", "identity", host), One("Phone", "none", guest)
    assert h("address 8000 the-address").startswith("address")
    address = open("the-address").read().strip()
    h("keep fe01:1")
    g("dial fe01 the-address")
    g('send fe01 g 0 ={"t":"hello","sid":"fe01","response":"x"}')
    assert h("next fe01 h 0 15000").startswith("frame")
    h('send fe01 h 0 ={"t":"finish","finish":"x"}')
    assert g("next fe01 g 0 15000").startswith("frame")
    for n in (1, 2, 3):
        assert h(f"send fe01 h {n} ={FRAME}{n}") == "sent" and g(f"send fe01 g {n} ={FRAME}{n}") == "sent"
    assert g("next fe01 g 1 8000").startswith("frame") and h("next fe01 h 1 8000").startswith("frame")
    time.sleep(0.5)
    return address, h.end() | g.end()


address, bad = play({}, {})
WORDS = {"the private key": KEY, "its hex": KEY.hex().encode(), "the shared key": PSK, "its hex, too": PSK.hex().encode(), "iroh's key": FAR, "iroh's key as text": base64.b64encode(FAR), "the address": address.encode()[-40:], "a frame": FRAME.encode()}
total = 0
for what in sys.argv[3:] or WORDS:
    for who in ("host", "guest"):
        if who == "guest" and what in ("the private key", "its hex", "its hex, too"):
            continue  # it has none of these; the shared key is in the address
        for f in pathlib.Path(".").glob("out*"):
            f.unlink()
        watch = {"LD_PRELOAD": os.path.abspath("freed.so"), "FREED_TO": os.path.abspath("out"), "FREED_WORD": bytes(b ^ 0x5A for b in WORDS[what]).hex(), "FREED_PIECE": "10"}
        _, r = play(*((watch, {}) if who == "host" else ({}, watch)))
        assert r == 0 and os.path.exists("out.watched"), "nobody looked"
        found = subprocess.run([sys.executable, TOOL / "freed.py", "out"], capture_output=True, text=True).stdout
        places = [[re.sub(r"_[0-9a-f]{12,}$", "", l.strip()) for l in p.split("\n")[1:]] for p in re.split(r"(?m)^UTF-", found)[1:]]
        places = [[l for l in p if l and not l.endswith("places")] for p in places]
        # The first function that is not std's.
        own = [p for p in places if not next((l for l in p if not l.lstrip("~").startswith("std")), "").lstrip("~").startswith("road_check")]
        known = []
        if what == "a frame":
            known = [p for p in own if not next((l for l in p if not l.lstrip("~").startswith("std")), "").lstrip("~").startswith("road_")]
            own = [p for p in own if p not in known]
        total += len(own)
        print(f"{'ok     ' if not own else 'FAILED '} {who}, {what}: {len(own)} places ({len(places) - len(own)} of the program around it{f", {len(known)} of the library, known" if known else ""})", flush=True)
        for p in own:
            print("        " + " < ".join(p[:7]))
print(f"{total} places")
sys.exit(total != 0)
