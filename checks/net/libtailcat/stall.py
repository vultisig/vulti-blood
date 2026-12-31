"""A forwarder that can stand still: stall.py PORT TO_PORT FILE, both on 127.0.0.1. While FILE is there nothing passes, either way, and no connection ends; what waited goes on when
it is gone. In front of a test's relay: a machine too busy to run for a second. The relay's connections must go through it from the start."""
import os
import socket
import sys
import threading
import time

port, to, name = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
l = socket.create_server(("127.0.0.1", port), backlog=256)


def carry(a, b):
    try:
        while d := a.recv(65536):
            while os.path.exists(name):
                time.sleep(0.001)
            b.sendall(d)
    except OSError:
        pass
    for s in (a, b):
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


print("forwards", flush=True)
while True:
    a = l.accept()[0]
    b = socket.create_connection(("127.0.0.1", to))
    for x, y in ((a, b), (b, a)):
        x.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        threading.Thread(target=carry, args=(x, y), daemon=True).start()
