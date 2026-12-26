"""A proxy before a relay on 127.0.0.1 that keeps what was said to it (judge.py, ../direct/judge.py)."""
import socket
import threading
import time

lasted = []  # how long each connection stood that has ended
said = []  # what each connection said to the relay


def proxy(relay):
    l = socket.create_server(("127.0.0.1", 0))

    def carry(a, b, keep):
        began = time.monotonic()
        try:
            while d := a.recv(65536):
                if keep is not None:
                    keep.extend(d)
                b.sendall(d)
        except OSError:
            pass
        if keep is not None:
            lasted.append(time.monotonic() - began)
        for s in (a, b):
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass

    def run():
        while True:
            a, _ = l.accept()
            b = socket.create_connection(("127.0.0.1", relay))
            keep = bytearray()
            said.append(keep)
            threading.Thread(target=carry, args=(a, b, keep), daemon=True).start()
            threading.Thread(target=carry, args=(b, a, None), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    return l.getsockname()[1]


def records(b):
    """The kinds of TLS records in it: 22 alone is a ClientHello and no more."""
    out, at = [], 0
    while at + 5 <= len(b):
        out.append(b[at] if b[at] != 23 else (23, len(b[at:])))
        at += 5 + int.from_bytes(b[at + 3 : at + 5])
    return out


def silent():
    return len(said) > 0 and all(records(x) in ([22], [22, 20]) for x in said)
