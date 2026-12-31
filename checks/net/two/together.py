"""together.py VULTI_UI VAULT NEW_FOLDER GAP [TIMES] [MOST]: two devices of a TEST vault (make.py) start on this machine GAP seconds apart and are opened at once, as by a person who
opens both: how long until each says that the other is connected, from the start of the second one, and whether a person read "Failed" meanwhile. Who starts first
changes with each time. VULTI_NET says the way; by relays of its own: DELAY=50 checks/net/iroh/app/pair.sh IROH_RELAY python3 -I checks/net/two/together.py ...
Exit 1 when one took more than MOST seconds (10) or said Failed. Both logs of each time stay in NEW_FOLDER."""
import os, pathlib, shutil, signal, subprocess, sys, time
ui, vault, new, gap = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(), pathlib.Path(sys.argv[3]).absolute(), float(sys.argv[4])
times = int(sys.argv[5]) if len(sys.argv) > 5 else 10; most = float(sys.argv[6]) if len(sys.argv) > 6 else 10; new.mkdir(); bad = 0; took = []; LOOKS = 380
now = lambda: int(time.time() * 1000)
for n in range(times):
    d = new / f"{n:02d}"; d.mkdir(); order = "ab" if n % 2 == 0 else "ba"; ps = {}; began = {}
    for i, w in enumerate(order):
        shutil.copytree(vault / w, d / w); o = "BA"["ab".index(w)]
        (d / f"{w}.txt").write_text("wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\npress\tInbox\n" + f"sleep\t0.2\nexpectnot\tMac {o}, Failed\nexpectnot\tMac {o}, Connected\n" * LOOKS + "end\n")
    for i, w in enumerate(order):
        if i: time.sleep(max(0, began[order[0]] / 1000 + gap - time.time()))
        began[w] = now(); ps[w] = subprocess.Popen([ui, "walk", str(d / w), str(d / f"{w}.txt")], stdout=open(d / f"{w}.log", "wb"), stderr=subprocess.STDOUT, start_new_session=True, env={"VULTI_THREADS": "1", **os.environ, "VULTI_STAMPS": "1", "VULTI_NAME": f"Mac {w.upper()}", "VULTI_XFER": str(d / w / "kit"), "VULTI_LINK": str(d / "nobody")})
    linked = {}; failed = {}; t0 = began[order[1]]
    while len(linked) < 2 and now() < t0 + 85000 and any(p.poll() is None for p in ps.values()):
        time.sleep(.2)
        for w in "ab":
            for l in (d / f"{w}.log").read_text(errors="replace").splitlines():
                if l.startswith("FAIL expectnot") and l.rsplit("@", 1)[1].isdigit(): (linked if ", Connected" in l else failed).setdefault(w, (int(l.rsplit("@", 1)[1]) - t0) / 1000)
    time.sleep(.5)
    for p in ps.values():
        if p.poll() is None: os.killpg(p.pid, signal.SIGKILL)
        p.wait()
    worst = max(linked.values()) if len(linked) == 2 else None; good = worst is not None and worst <= most and not failed; bad += not good; took.append(worst)
    print(("ok   " if good else "BAD  ") + f"{gap:g} s apart, {order[0]} first: " + ", ".join(f"{w} linked after {linked[w]:.1f} s" if w in linked else f"{w} NOT linked" for w in "ab") + "".join(f", {w} said Failed at {s:.1f} s" for w, s in failed.items()), flush=True)
print(f"together: {'FAILED' if bad else 'ok'}: {gap:g} s apart, {times - bad} of {times} within {most:g} s and without Failed; " + " ".join("never" if t is None else f"{t:.1f}" for t in took)); sys.exit(bad > 0)
