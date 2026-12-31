"""slow.py MS FROM=TO ...: a TCP forwarder that keeps every byte MS milliseconds each way, for a kernel without netem. The connection itself costs a round trip."""
import asyncio, sys
D = float(sys.argv[1]) / 1000
async def pump(r, w):
    q = asyncio.Queue(); loop = asyncio.get_running_loop()
    async def out():
        while True:
            t, b = await q.get()
            await asyncio.sleep(max(0, t - loop.time()))
            if b is None:
                try: w.close()
                except Exception: pass
                return
            try: w.write(b); await w.drain()
            except Exception: return
    o = asyncio.create_task(out())
    try:
        while b := await r.read(65536): q.put_nowait((loop.time() + D, b))
    except Exception: pass
    q.put_nowait((loop.time() + D, None)); await o
def serve(to):
    h, p = to.split(":")
    async def f(r, w):
        await asyncio.sleep(2 * D)     # the connection itself costs a round trip
        try: r2, w2 = await asyncio.open_connection(h, int(p))
        except Exception: w.close(); return
        await asyncio.gather(pump(r, w2), pump(r2, w))
    return f
async def main():
    for a in sys.argv[2:]:
        l, to = a.split("="); h, p = l.split(":"); await asyncio.start_server(serve(to), h, int(p))
    await asyncio.Event().wait()
asyncio.run(main())
