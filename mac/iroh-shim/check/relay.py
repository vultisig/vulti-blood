#!/usr/bin/env python3
"""A relay for the check alone, on 127.0.0.1: relay.py FILE_FOR_THE_PORT

What iroh 1.7.0 asks of a relay, read from iroh-relay 1.7.0's client: GET /ping, then a WebSocket on /relay, a challenge, and datagrams handed on
by key. iroh's own server needs crates that vulti's lock file does not have. NOT a relay for anything else: no TLS, and the
answer to the challenge is not verified (whoever names a key gets its datagrams; the QUIC session inside is what protects them).
It prints what it handed on when it is stopped: counts, no keys and no contents."""
import asyncio, base64, hashlib, os, signal, struct, sys

CHALLENGE, AUTH, CONFIRMS, C_ONE, C_MANY, R_ONE, R_MANY, PING, PONG = 0, 1, 2, 4, 5, 6, 7, 9, 10
here, seen = {}, {"clients": 0, "datagrams": 0, "bytes": 0, "nowhere": 0}


def frame(data):
    n = len(data)
    head = bytes([0x82, n]) if n < 126 else b"\x82\x7e" + struct.pack(">H", n) if n < 65536 else b"\x82\x7f" + struct.pack(">Q", n)
    return head + data


async def message(r, w):
    """The next binary message; None at the end."""
    whole = b""
    while True:
        a, b = await r.readexactly(2)
        n = b & 127
        if n == 126: n, = struct.unpack(">H", await r.readexactly(2))
        elif n == 127: n, = struct.unpack(">Q", await r.readexactly(8))
        if n > 1 << 20 or not b & 128: return None
        mask = await r.readexactly(4)
        data = await r.readexactly(n)
        pad = (mask * (n // 4 + 1))[:n]
        data = (int.from_bytes(data, "big") ^ int.from_bytes(pad, "big")).to_bytes(n, "big")
        op = a & 15
        if op == 8: return None
        if op == 9: w.write(bytes([0x8A, len(data)]) + data); continue
        if op == 10: continue
        whole += data
        if a & 128: return whole


async def serve(r, w):
    key = None
    try:
        head = (await r.readuntil(b"\r\n\r\n")).decode("latin1").split("\r\n")
        path = head[0].split()[1]
        fields = {k.lower(): v.strip() for k, _, v in (l.partition(":") for l in head[1:] if l)}
        if path != "/relay":
            code = {"/ping": "200 OK", "/generate_204": "204 No Content"}.get(path, "404 Not Found")
            w.write(f"HTTP/1.1 {code}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".encode()); await w.drain(); return
        offered = [v.strip() for v in fields["sec-websocket-protocol"].split(",")]
        accept = base64.b64encode(hashlib.sha1((fields["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        w.write(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {accept}\r\n"
                f"Sec-WebSocket-Protocol: {offered[0]}\r\n\r\n".encode())
        w.write(frame(bytes([CHALLENGE]) + os.urandom(16))); await w.drain()
        m = await message(r, w)
        # postcard: the key as 32 bytes (or its length first), the signature with its length first.
        if not m or m[0] != AUTH: print("relay: no answer to the challenge", flush=True); return
        key = m[1:33] if len(m) == 98 else m[2:34]
        w.write(frame(bytes([CONFIRMS]))); await w.drain()
        seen["clients"] += 1
        here[key] = w
        while (m := await message(r, w)) is not None:
            if m[0] == PING: w.write(frame(bytes([PONG]) + m[1:]))
            elif m[0] in (C_ONE, C_MANY):
                to = here.get(m[1:33])
                if to is None: seen["nowhere"] += 1; continue
                seen["datagrams"] += 1; seen["bytes"] += len(m)
                to.write(frame(bytes([m[0] + 2]) + key + m[33:]))
                await to.drain()
    except (asyncio.IncompleteReadError, ConnectionError, OSError): pass
    finally:
        if here.get(key) is w: del here[key]
        w.close()


async def main():
    s = await asyncio.start_server(serve, "127.0.0.1", 0, limit=1 << 21)
    with open(sys.argv[1] + ".new", "w") as f: f.write(str(s.sockets[0].getsockname()[1]))
    os.rename(sys.argv[1] + ".new", sys.argv[1])
    stop = asyncio.Event()
    for n in (signal.SIGTERM, signal.SIGINT): asyncio.get_running_loop().add_signal_handler(n, stop.set)
    await stop.wait()
    print("relay:", ", ".join(f"{k} {v}" for k, v in seen.items()), flush=True)
    os._exit(0)

asyncio.run(main())
