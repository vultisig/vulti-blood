"""liar.py LISTEN TO KEY_A KEY_B: between one device and its relay (both on 127.0.0.1, no TLS), a relay that lies: what comes from A is said to come from B, and
what the device then sends to B goes to A. So the device hears a stranger under the name of one of its own."""
import asyncio, sys
here, to, A, B = int(sys.argv[1]), int(sys.argv[2]), bytes.fromhex(sys.argv[3]), bytes.fromhex(sys.argv[4])
async def frames(r, w, old, new):
    head = await r.readuntil(b"\r\n\r\n"); w.write(head)
    while True:
        h = await r.readexactly(2); n = h[1] & 127
        if n == 126: e = await r.readexactly(2); n = int.from_bytes(e, "big")
        elif n == 127: e = await r.readexactly(8); n = int.from_bytes(e, "big")
        else: e = b""
        m = await r.readexactly(4) if h[1] & 128 else b""; b = await r.readexactly(n)
        if m: b = bytes(x ^ m[i & 3] for i, x in enumerate(b))
        # Type, key, packets: the key alone.
        if b[1:33] == old: b = b[:1] + new + b[33:]
        if m: b = bytes(x ^ m[i & 3] for i, x in enumerate(b))
        w.write(h + e + m + b); await w.drain()
async def one(r, w):
    r2, w2 = await asyncio.open_connection("127.0.0.1", to)
    try: await asyncio.gather(frames(r, w2, B, A), frames(r2, w, A, B))
    except (asyncio.IncompleteReadError, OSError): pass
    w.close(); w2.close()
async def main(): await (await asyncio.start_server(one, "127.0.0.1", here)).serve_forever()
asyncio.run(main())
