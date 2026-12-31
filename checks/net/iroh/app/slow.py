"""slow.py MS FROM=TO ...: a TCP forwarder that keeps every byte MS milliseconds each way, for a kernel without netem. The connection itself costs a round trip.
CUT names a file: once it is there, with a number of seconds in it, every connection ends and none is let in for that long.
WAY names a file with a JSON object that is looked at 30 times a second, for a way that changes while two apps stand on it (checks/net/two/faults.py):
  ms: as MS, from now on    gone: "cut" (all ends, none is let in) or "silent" (nothing passes and nobody is told; what waited goes on when it is back, as TCP sends
  again)    lost: how often a piece is lost, 0 to 1: it and what follows it come 200 to 400 ms later, as TCP has it    kbit: no more than that in a second, each way"""
import asyncio, json, os, random, sys
D = float(sys.argv[1]) / 1000
CUT = os.environ.get("CUT", ""); away = 0; live = set(); WAY = os.environ.get("WAY", ""); way = {}
async def changer():
    global way; said = None
    while WAY:
        await asyncio.sleep(.03)
        try: t = open(WAY).read(); new = json.loads(t)
        except (OSError, ValueError): continue
        if t != said:
            said = t; way = new
            if way.get("gone") == "cut":
                for w in list(live): w.transport.abort()
async def cutter():
    global away; done = 0
    while CUT:
        await asyncio.sleep(.03)
        try: at = os.stat(CUT).st_mtime_ns
        except OSError: continue
        if at == done: continue
        done = at; away = asyncio.get_running_loop().time() + float(open(CUT).read())
        for w in list(live): w.transport.abort()
def when(due, n):
    """When a piece of n bytes is through, that comes behind one that is through at `due`."""
    t = max(asyncio.get_running_loop().time() + way.get("ms", D * 1000) / 1000 + (random.uniform(.2, .4) if n and random.random() < way.get("lost", 0) else 0), due)
    return t + n * 8 / way["kbit"] / 1000 if way.get("kbit") else t
async def pump(r, w):
    q = asyncio.Queue(); loop = asyncio.get_running_loop(); due = 0
    async def out():
        while True:
            t, b = await q.get()
            await asyncio.sleep(max(0, t - loop.time()))
            while way.get("gone") == "silent": await asyncio.sleep(.03)
            if b is None:
                try: w.close()
                except Exception: pass
                return
            try: w.write(b); await w.drain()
            except Exception: return
    o = asyncio.create_task(out())
    try:
        while b := await r.read(65536): due = when(due, len(b)); q.put_nowait((due, b))
    except Exception: pass
    q.put_nowait((when(due, 0), None)); await o
def serve(to):
    h, p = to.split(":")
    async def f(r, w):
        if asyncio.get_running_loop().time() < away or way.get("gone") == "cut": w.transport.abort(); return
        await asyncio.sleep(2 * way.get("ms", D * 1000) / 1000)     # the connection itself costs a round trip
        try: r2, w2 = await asyncio.open_connection(h, int(p))
        except Exception: w.close(); return
        live.update((w, w2))
        await asyncio.gather(pump(r, w2), pump(r2, w)); live.difference_update((w, w2))
    return f
async def main():
    for a in sys.argv[2:]:
        l, to = a.split("="); h, p = l.split(":"); await asyncio.start_server(serve(to), h, int(p))
    await asyncio.gather(cutter(), changer()); await asyncio.Event().wait()
asyncio.run(main())
