#!/usr/bin/env python3
"""A forwarder on 127.0.0.1 that cuts every connection through it after EVERY ms (0: never), and holds each piece DELAY ms:
dropper.py TARGET_PORT EVERY PORT_FILE [DELAY]"""
import os, socket, sys, threading, time
target, every, name = int(sys.argv[1]), int(sys.argv[2]) / 1000, sys.argv[3]
delay = int(sys.argv[4]) / 1000 if len(sys.argv) > 4 else 0
live, lock, cuts = [], threading.Lock(), 0

def pump(a, b):
    try:
        while (d := a.recv(65536)):
            if delay: time.sleep(delay)
            b.sendall(d)
    except OSError: pass
    for s in (a, b):
        try: s.shutdown(socket.SHUT_RDWR)
        except OSError: pass

def cutter():
    global cuts
    while True:
        time.sleep(every)
        with lock: now, live[:] = live[:], []
        for s in now:
            try: s.shutdown(socket.SHUT_RDWR); cuts += 1
            except OSError: pass

l = socket.create_server(("127.0.0.1", 0))
open(name + ".new", "w").write(str(l.getsockname()[1])); os.rename(name + ".new", name)
if every: threading.Thread(target=cutter, daemon=True).start()
while True:
    a, _ = l.accept()
    b = socket.create_connection(("127.0.0.1", target))
    for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    with lock: live += [a, b]
    threading.Thread(target=pump, args=(a, b), daemon=True).start()
    threading.Thread(target=pump, args=(b, a), daemon=True).start()
