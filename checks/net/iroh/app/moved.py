#!/usr/bin/env python3
"""moved.py VULTI_UI VAULT NEW_FOLDER TIMES [MOST] [MODE ...]: two devices of a TEST vault (a folder with `a` and `b`, linked once) whose home relays change: of one, of the other, of both. Each has its own way to iroh's
four relays, on which one is near, so that this decides where each is at home; the old homes always differ. MODE: restart (both are ended and started again), asleep (both stand still for 9 s, their connections gone),
awake (the home of whoever changes is cut off; nobody tells the app). A login saved on one has to reach the other: seconds from the start, the wake, the cut. By iroh's relays alone:
    DELAY=1 VULTI_NET=i pair.sh IROH_RELAY python3 -I moved.py ...      needs root, and the walk's `at`. Exit 1 when one took more than MOST (60) seconds."""
import asyncio, os, pathlib, random, shutil, signal, statistics, subprocess, sys, threading, time
ui, vault, new, N = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(), pathlib.Path(sys.argv[3]).absolute(), int(sys.argv[4]); most = float(sys.argv[5]) if len(sys.argv) > 5 else 60
modes = sys.argv[6:] or ["restart", "asleep", "awake"]; dice = random.Random(int(os.environ.get("SEED", "1"))); new.mkdir(); NAMES = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]
near, dead, live = {"a": 1, "b": 2}, {"a": set(), "b": set()}, {"a": {}, "b": {}}
async def carry(r, w, w_, i):
    loop = asyncio.get_running_loop(); q = asyncio.Queue()
    async def out():
        while True:
            t, b = await q.get(); await asyncio.sleep(max(0, t - loop.time()))
            try:
                if b is None: w.close(); return
                w.write(b); await w.drain()
            except Exception: return
    o = asyncio.create_task(out())
    try:
        while b := await r.read(65536): q.put_nowait((loop.time() + (.003 if near[w_] == i else .06), b))
    except Exception: pass
    q.put_nowait((loop.time(), None)); await o
def serve(w_, i):
    async def f(r, w):
        if i in dead[w_]: w.transport.abort(); return
        await asyncio.sleep(.006 if near[w_] == i else .12)
        try: r2, w2 = await asyncio.open_connection(f"127.1.0.{i}", 443)
        except Exception: w.close(); return
        live[w_][w] = i; live[w_][w2] = i; await asyncio.gather(carry(r, w2, w_, i), carry(r2, w, w_, i)); live[w_].pop(w, 0); live[w_].pop(w2, 0)
    return f
loop = asyncio.new_event_loop()
async def begin():
    for k, w_ in enumerate("ab"):
        for i in range(1, 5): await asyncio.start_server(serve(w_, i), f"127.2.{k}.{i}", 443)
threading.Thread(target=loop.run_forever, daemon=True).start(); asyncio.run_coroutine_threadsafe(begin(), loop).result()
def cut(w_, only=None): loop.call_soon_threadsafe(lambda: [w.transport.abort() for w, i in list(live[w_].items()) if only is None or i == only])
for k, w_ in enumerate("ab"): (new / f"hosts-{w_}").write_text("127.0.0.1 localhost\n" + "".join(f"127.2.{k}.{i} {n} {n}.\n" for i, n in enumerate(NAMES, 1)))
ms = lambda: int(time.time() * 1000); OPEN = ["wait\tlocked\t8", "drop\t/x/picture.png", "wait\temergencyopen\t20", "type\tVault name\tblood test one", "press\tOpen", "wait\tunlocked\t10"]
save = lambda s: ["nav\tadd", f"type\t#0\t{s}.example", "type\t#1\tzed", f"type\t#2\tpass {s} x", "press\tSave"]; seek = lambda s, sec: [f"waitentry\t{s}.example\tpass {s} x\t{sec}"]
def start(w_, d, lines, tag):
    (d / f"{w_}{tag}.txt").write_text("\n".join(OPEN + lines + ["end"]) + "\n")
    return subprocess.Popen(["unshare", "-m", "sh", "-c", 'mount --bind "$1" /etc/hosts; shift; exec "$@"', "x", str(new / f"hosts-{w_}"), ui, "walk", str(d / w_), str(d / f"{w_}{tag}.txt")], stdout=open(d / f"{w_}{tag}.log", "wb"), stderr=subprocess.STDOUT, start_new_session=True,
        env={**os.environ, "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_NAME": f"Mac {w_.upper()}", "VULTI_XFER": str(d / w_ / "kit"), "VULTI_LINK": str(d / "nobody")})
def end(ps):
    for p in ps.values():
        try: os.killpg(p.pid, signal.SIGKILL)
        except ProcessLookupError: pass
        p.wait()
def seen(d, w_, tag, s):
    for l in (d / f"{w_}{tag}.log").read_text(errors="replace").splitlines():
        if f" waitentry {s}.example" in l: return (int(l.rsplit("@", 1)[1]), l.startswith("ok"))
def until(f, sec):
    t = time.time() + sec
    while time.time() < t:
        if x := f(): return x
        time.sleep(.05)
bad = 0; all_ = {}
for n in range(N):
    mode, who = modes[n % len(modes)], ("a", "b", "ab")[n // len(modes) % 3]; d = new / f"{n:03d}"; d.mkdir(); s, o = ("ab", "ba")[n // 2 % 2]; dead["a"].clear(); dead["b"].clear()
    near["a"], near["b"] = dice.sample(range(1, 5), 2); was = dict(near)
    for w_ in "ab": shutil.copytree(vault / w_, d / w_)
    T = ms() + 13000; more = most + 20
    two = {s: save("one"), o: seek("one", 25)}
    if mode != "restart": two[s] += [f"at\t{T}"] + save("two") + [f"sleep\t{more}"]; two[o] += [f"at\t{T}"] + seek("two", most)
    else: two[s] += ["sleep\t60"]; two[o] += ["sleep\t60"]
    ps = {w_: start(w_, d, two[w_], "") for w_ in "ab"}; first = until(lambda: seen(d, o, "", "one"), 30); note = "" if first and first[1] else " (never linked before: does not count)"
    def move():
        for w_ in who:
            # What they do in truth: another place, so another relay is near. Never the one where the other is.
            near[w_] = dice.choice([i for i in range(1, 5) if i not in was.values()])
    if mode == "restart":
        time.sleep(1.5); end(ps); move(); t0 = ms(); ps = {w_: start(w_, d, {s: save("two") + [f"sleep\t{more}"], o: seek("two", most)}[w_], "2") for w_ in "ab"}; got = until(lambda: seen(d, o, "2", "two"), most + 25)
    else:
        time.sleep(max(0, (T - (9500 if mode == "asleep" else 300) - ms()) / 1000))
        if mode == "asleep":
            for p in ps.values(): os.killpg(p.pid, signal.SIGSTOP)
            cut("a"); cut("b"); move(); time.sleep(9); t0 = ms()
            for p in ps.values(): os.killpg(p.pid, signal.SIGCONT)
        else:
            t0 = ms(); move()
            for w_ in who: dead[w_].add(was[w_]); cut(w_, was[w_])
        got = until(lambda: seen(d, o, "", "two"), most + 25)
    end(ps); took = (got[0] - t0) / 1000 if got and got[1] else None; fine = took is not None and took <= most
    if note: print(f"--   {mode}, {who}{note}", flush=True); shutil.rmtree(d) if not os.environ.get("KEEP") else None; continue
    bad += not fine; all_.setdefault(f"{mode}, " + {"a": "one", "b": "one", "ab": "both"}[who], []).append(took); print(f"{'ok  ' if fine else 'BAD '} {mode}, home of {who} changed, {was} to {near}: " + (f"{took:.1f} s" if took is not None else f"NOT within {most:g} s"), flush=True)
    if fine: shutil.rmtree(d)
for k, v in sorted(all_.items()):
    g = [x for x in v if x is not None]; print(f"{k}: {len(g)} of {len(v)}" + (f", median {statistics.median(g):.1f} s, worst {max(g):.1f}" if g else ""))
print(f"moved: {'FAILED' if bad else 'ok'}: {sum(map(len, all_.values())) - bad} of {sum(map(len, all_.values()))}", flush=True); os._exit(bad > 0)
