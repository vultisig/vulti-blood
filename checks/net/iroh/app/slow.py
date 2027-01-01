"""slow.py MS FROM=TO ...: a TCP forwarder that keeps every byte MS milliseconds each way, for a kernel without netem. The connection itself costs a round trip.
CUT names a file: once it is there, with a number of seconds in it, every connection ends and none is let in for that long.
RATE: so many KB a second each way on each connection, and no more; 0 or nothing: as fast as it goes."""
import asyncio, os, sys
D = float(sys.argv[1]) / 1000
RATE = float(os.environ.get("RATE") or 0) * 1000; CUT = os.environ.get("CUT", ""); away = 0; live = set()
async def cutter():
    global away; done = 0
    while CUT:
        await asyncio.sleep(.03)
        try: at = os.stat(CUT).st_mtime_ns
        except OSError: continue
        if at == done: continue
        done = at; away = asyncio.get_running_loop().time() + float(open(CUT).read())
        for w in list(live): w.transport.abort()
async def pump(r, w):
    q = asyncio.Queue(64 if RATE else 0); loop = asyncio.get_running_loop()
    async def out():
        free = 0.0
        while True:
            t, b = await q.get()
            if RATE and b: free = max(free, t) + len(b) / RATE; t = free
            await asyncio.sleep(max(0, t - loop.time()))
            if b is None:
                try: w.close()
                except Exception: pass
                return
            try: w.write(b); await w.drain()
            except Exception: return
    o = asyncio.create_task(out())
    try:
        while b := await r.read(2048 if RATE else 65536): await q.put((loop.time() + D, b))
    except Exception: pass
    await q.put((loop.time() + D, None)); await o
def serve(to):
    h, p = to.split(":")
    async def f(r, w):
        if asyncio.get_running_loop().time() < away: w.transport.abort(); return
        await asyncio.sleep(2 * D)     # the connection itself costs a round trip
        try: r2, w2 = await asyncio.open_connection(h, int(p))
        except Exception: w.close(); return
        live.update((w, w2))
        await asyncio.gather(pump(r, w2), pump(r2, w)); live.difference_update((w, w2))
    return f
async def main():
    for a in sys.argv[2:]:
        l, to = a.split("="); h, p = l.split(":"); await asyncio.start_server(serve(to), h, int(p))
    await cutter(); await asyncio.Event().wait()
asyncio.run(main())
