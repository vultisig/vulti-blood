"""As ../road/freed.py for the C interface, which the Swift app uses: freed.py HEADERS LIBTAILCAT.a RELAY_JSON, under live.sh (`with`)."""
import base64
import json
import os
import pathlib
import re
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
TOOL = HERE.parents[2] / "blood/ui_secure"
headers, lib, relay = os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2]), json.load(open(sys.argv[3]))
src = (TOOL / "freed.c").read_text()
old = "    if (top > stack_top) top = stack_top;\n"
assert src.count(old) == 1
# On a thread the stack ends sooner than the main one does.
src = src.replace(old, """    { pthread_attr_t a; void *low; size_t size; uintptr_t *end = stack_top;
      if (pthread_getattr_np(pthread_self(), &a) == 0) { if (pthread_attr_getstack(&a, &low, &size) == 0) end = (uintptr_t *)((char *)low + size); pthread_attr_destroy(&a); }
      if (top > end) top = end; }
""")
open("freed-here.c", "w").write(src)
subprocess.run(["clang", "-std=c2x", "-O2", "-shared", "-fPIC", "freed-here.c", "-o", "freed.so", "-ldl"], check=True)
subprocess.run(["cc", "-g", "-O1", "-no-pie", "-I", headers, HERE / "freed.c", lib, "-o", "app", "-pthread", "-lm"], check=True)
KEY = bytes([0x40]) + bytes(range(0x41, 0x5f)) + b"\x41"
PSK = bytes(range(0xa1, 0xc1))
port = relay["derp_tls_port"]
json.dump({"key": "privkey:" + KEY.hex(), "preshared_key": "psk:" + PSK.hex(), "region": {"RegionID": 900, "RegionCode": "test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": port}]}}, open("config", "w"))
total = 0
# Where the shared key falls in the address depends on what is before it: all three ways.
marks = [base64.urlsafe_b64encode(b"\0" * k + PSK).decode()[8:32].encode() for k in range(3)]
for what, word in (("the private key", KEY), ("its hex", KEY.hex().encode()), ("the shared key", PSK), ("its hex, too", PSK.hex().encode()), *((f"the address ({k})", m) for k, m in enumerate(marks))):
    for f in pathlib.Path(".").glob("out*"):
        f.unlink()
    env = dict(os.environ, LD_PRELOAD=os.path.abspath("freed.so"), FREED_TO=os.path.abspath("out"), FREED_WORD=bytes(b ^ 0x5A for b in word).hex(), FREED_PIECE="10")
    r = subprocess.run(["./app", "config"], env=env, capture_output=True, text=True, timeout=60)
    assert r.stdout == "done\n" and os.path.exists("out.watched"), r.stderr
    found = subprocess.run([sys.executable, TOOL / "freed.py", "out"], capture_output=True, text=True).stdout
    places = re.split(r"(?m)^UTF-", found)[1:]
    total += len(places)
    print(f"{'ok     ' if not places else 'FAILED '} {what}: {len(places)} places", flush=True)
    for p in places:
        print("        " + " < ".join(l.strip() for l in p.split("\n")[1:6] if l and not l.endswith("places")))
sys.exit(total != 0)
