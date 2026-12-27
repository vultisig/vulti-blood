"""lib12.py LIB SIDE AREA: a server and a client by the C library on this relay: does it come through, tc_info's relay_error, and how the dial ends"""
import sys, os, json, time
sys.path.insert(0, "SCRATCH/mac3/e75/vb/checks/net/libtailcat")
a = sys.argv[1:]; sys.argv = ["x"]
from live import *
l = Lib(a[0]); reg = json.load(open(a[2]))
if a[1] == "go": reg["Nodes"][0]["InsecureForTests"] = True
s, address = server(l, reg); ln = U64(need(l.handle("server_listen", s, NONE, 47001, 1))); threading.Thread(target=echoes, args=(l, ln), daemon=True).start(); time.sleep(3)
print(a[1], "server, tc_info relay_error:", repr(json.loads(need(l.text("info", s, NONE))).get("relay_error", "")), flush=True)
c = U64(need(l.handle("client_new", J({"address": address})))); t = time.monotonic(); r = l.handle("client_dial", c, l.token(10), 47001, 1)
print(a[1], f"client: {'came through, ' + str(there_and_back(l, r[1], 1000) is not None) if r[0] == OK else 'status %d: %s' % r} after {time.monotonic() - t:.1f} s", flush=True); os._exit(0)
