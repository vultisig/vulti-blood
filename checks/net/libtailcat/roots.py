"""How long a relay's connection waits for the system's roots: roots.py LIB [COUNT]. No relay is needed: from tc_server_start until a
connection arrives at a port here, which a server opens once it has them. On a Mac and on Linux; nothing leaves the machine."""
import socket
import statistics
import sys
import time

import live
from live import *

l = Lib(sys.argv[1])
n = int(sys.argv[2]) if len(sys.argv) > 2 else 15
s = socket.create_server(("127.0.0.1", 0), backlog=64)


def start():
    h = U64(need(l.handle("server_new", J({"region": region(s.getsockname()[1])}))))
    began = time.monotonic()
    need(l.plain("server_start", h, NONE))
    return h, began


ms = []
for _ in range(n):
    h, began = start()
    c, _a = s.accept()
    ms.append((time.monotonic() - began) * 1000)
    c.close()
    l.close(h)
print(f"the first {ms[0]:.2f} ms, the others {statistics.median(ms[1:]):.2f} ms ({min(ms[1:]):.2f} to {max(ms[1:]):.2f}), {n} in all")
os._exit(0)
