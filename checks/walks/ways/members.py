"""members.py VULTI_UI TOOLS NEW_FOLDER DEVICES LOGINS [WALKS]: ways.py's walks with another person's device, e, on a fourth seat: two or three owner devices share with it by a code; then each of them gives and ends shares, e saves logins and changes shared ones, and
all save, lock, quit, are killed and come back while ways are cut by lot, e's too. The model says who may have what: e finds a password only if its login was shared while it had that one; what e saved is in the vault once, and a change of e's to a login of the owner's waits for the owner once. e changes only what the owner made.
REMOVE=1: then one owner device removes e while the others, and e, are off, locked or cut by lot: nothing that a device saves once it knows comes to e, nothing that e saves once all know comes to the vault, and an e that was there is empty. E=on: e is always there. ways.py says the rest."""
import os, pathlib, sys
exec(compile((pathlib.Path(sys.argv[0]).resolve().parent / "ways.py").read_text(), "ways.py", "exec"), g := {**globals(), "__name__": "ways"}); globals().update({k: v for k, v in g.items() if k != "__name__"})
SEAT["e"] = 3; WHO[3] = "e"; ip["e"] = 98; g["SEATS"] = 4; TOOK, SAVED = [], []; cut = None
class Member(Walk):
    def lives(s): return D + "e"
    def begin(s):
        """Shared with e by a code, with two logins that were there before."""
        s.e = e = Dev("e", s.home / "e", s.tag); s.forbidden, s.removed, s.keeps, s.sent = {}, False, set(), {}; a = s.d["a"]; e.up(); e.must("wait\tlocked\t9")
        for n in (1, 2): a.must("esc", "nav\tadd", f"type\t#0\tfirst{n}.example", "type\t#1\tzed", f"type\t#2\tTest-first{n}", "press\tSave\t9"); l = Login(f"first{n}.example", f"Test-first{n}"); s.plain(l); s.logins.append(l); s.shown(a, l); s.turn(a, l)
        a.must("sharepage", "press\tShow share code", "rest\t2", "savekey\t/x/share.png"); e.must("drop\t/x/share.png"); a.must("shown\tShare\t20", "press\tShare", "shown\tDone\t30", "press\tDone"); e.must("shown\tDone\t30", "press\tDone"); a.do("esc"); s.d["e"] = e
        s.hosts = [x["host"] for x in s.base["E"].values() if x["host"]][::max(1, len(s.base["E"]) // 12)]; s.look(True)
    def plain(s, l, by=False): l.shared, l.allowed, l.by, l.asked = by, {l.word} if by else set(), by, False
    def give(s, y): x = y.do("gives")[1].split()[1:]; return any(i.startswith("member:") for i in x), {i for i in x[1:] if not i.startswith("member:")}
    def model(s, l):
        if not hasattr(l, "allowed"): s.plain(l)
        return l
    def ready(s, y, l, what):
        """Only who knows how it stands changes it: then there is one right answer."""
        s.model(l); return (l.host in s.give(y)[1]) == l.shared and not (l.asked and what == "delete")
    def will(s, l, word):
        if s.model(l).shared and not s.removed: l.allowed.add(word)
    def turn(s, y, l):
        on = not l.shared
        if on and not s.removed: l.allowed.add(l.word)
        y.must(f"shares\t{l.host}\t{'on' if on else 'off'}"); l.shared = on; end = time.time() + 9
        while (l.host in s.give(y)[1]) != on and time.time() < end: y.do("rest\t0.1")
        if (l.host in s.give(y)[1]) != on: fault(f"{s.tag}: {y.w}: {l.host} was turned {'on' if on else 'off'} and is not")
        y.do("esc"); y.do("nav\tback"); y.do("nav\tback"); s.did["give" if on else "end"] += 1; say(y.w, l.host, "is shared" if on else "is shared no more")
    def finds(s):
        """What e's Get finds: (site asked, password, how)."""
        with lock: q = [l.host for l in s.logins] + s.hosts
        out = []
        for i in range(0, len(q), 40):
            good, said = s.e.do("finds\t" + "|".join(q[i:i + 40]))
            if not good: raise No("e: finds: " + said)
            out += [(h, w, k) for h, _, w, k in (x.split(",") for x in said.split()[1:])]
        return out
    def look(s, whole=False):
        """e may have no more than it was given. whole: and all of it, as it is now. Gives what is wrong."""
        got = s.finds(); bad = []; now_ = collections.defaultdict(set)
        with lock: all_ = {l.host: s.model(l) for l in s.logins}
        for h, w, k in got:
            l = all_.get(h)
            if l is None: bad.append(f"LEAK: e finds {w} of {h}, which was never shared")
            elif w in s.forbidden.get(h, ()): bad.append(f"LEAK: e finds {w} of {h}, saved after its removal")
            elif w not in l.allowed: bad.append(f"LEAK: e finds {w} of {h}, which was not shared while it had that")
            else: now_[h].add((w, k))
        for b in bad: fault(f"{s.tag}: {b}")
        s.did["looked"] += 1; out = []
        if whole:
            for h, l in all_.items():
                theirs = {w for w, k in now_[h] if k == "theirs"}; own = {w for w, k in now_[h] if k != "theirs"}
                if theirs != ({l.word} if l.shared and not l.gone else set()): out.append(f"e finds {theirs or 'nothing'} of {h}, now {'deleted' if l.gone else l.word}, {'shared' if l.shared else 'not shared'}")
                if own and not l.asked: s.keeps.add(h)
        return out
    def act(s, w):
        if w == "e": return s.other()
        y = s.d[w]
        if y.open and s.r.random() < .22:
            st = y.state()
            if not st["open"]: return
            if st["screen"] != "unlocked" or st["sheet"]: s.home_(y)
            y.do("esc")
            with lock:
                c = [l for l in s.logins if not l.gone and not l.busy]
                if not c: return
                l = s.r.choice(c[-12:]); l.busy = True
            try:
                if not y.do(f"seen\t{l.host}\t{l.word}\t{s.r.choice([0, 2])}")[0] or not s.ready(y, l, "share"): s.did["not there yet"] += 1; return
                s.turn(y, l)
            finally: l.busy = False
            return
        return super().act(w)
    def saves(s, host, word):
        """A login saved on e: it says so when it is on the disk."""
        e = s.e; e.do("esc"); e.do("press\tClear"); e.must("press\tAdd", "press\tLogin", f"type\tSite\t{host}", "type\tUsername\tzed", f"type\tPassword\t{word}", "press\tSave\t9"); k = e.state()
        for _ in range(100):
            if not k["sheet"] and k["screen"] == "locked": return
            e.do("rest\t0.1"); k = e.state()
        raise No(f"e: the form stays: {k}")
    def other(s):
        e, r = s.e, s.r
        if e.p.poll() is not None: 
            if r.random() < .5: e.up(); e.must("wait\tlocked\t9"); s.did["e starts"] += 1
            else: time.sleep(r.random() * 3)
            return
        what = r.choices(["save", "change", "rest", "quit", "kill"], [34, 10, 20, 3, 2])[0]; say("e", what)
        if what == "save":
            s.n += 1; l = Login(f"n{s.n}e.example", f"Test-{s.n}!e"); s.plain(l, True); l.busy = True; s.logins.append(l)
            try: s.saves(l.host, l.word); l.busy = False; s.sent[l.host] = now()
            except Exception: s.logins.remove(l); raise
        elif what == "change":
            with lock:
                c = [l for l in s.logins if s.model(l).shared and not l.by and not l.gone and not l.busy and not l.asked]
                if not c or len(s.waiting) > 8: return
                l = r.choice(c[-12:]); l.busy = True
            try:
                if (l.host, l.word, "theirs") not in s.finds(): s.did["e has it not yet"] += 1; return
                s.n += 1; word = f"Test-{s.n}!ec"; e.do("press\tClear"); e.must(f"type\t#0\t{l.host}", "press\tGet", "rest\t0.3", "press\tEdit", "rest\t0.2", f"type\tPassword\t{word}"); l.allowed.add(word); l.asked = True; e.must("press\tSave\t9", "rest\t0.5")
                if e.state()["sheet"]: raise No("e: the change's form stays")
                s.waiting.append((l.host, "zed", word))
            finally: l.busy = False; e.do("esc"); e.do("press\tClear")
        elif what == "rest": e.do(f"rest\t{r.random() * 6:.2f}")
        elif what == "quit": e.do("leave\tquit"); e.p.wait(40)
        elif what == "kill": e.kill()
        s.did["e " + what] += 1
        if e.p.poll() is None: s.look()
    def times(s):
        """When each login that e saved was shown by an open owner device, where no way of anybody's was cut from 12 s before until then, or 9 s after it, and one was open all that time."""
        super().times(); live, bad_ = 0, []; seen, opens = collections.defaultdict(list), collections.defaultdict(list)
        for w in D:
            for f in sorted(new.glob(f"{s.tag}-{w}[0-9]*.log")):
                op = t = 0
                for l in open(f, errors="replace"):
                    c = l.split(); t = int(c[-1].lstrip("@")) if c and re.fullmatch(r"@?\d{13}", c[-1]) else t
                    if l.startswith("@@ open "): op = t
                    elif l.startswith("@@ shut ") and op: opens[w].append((op, t)); op = 0
                    elif l.startswith("@@ ") and len(c) > 3: seen[c[1]].append(t)
                if op: opens[w].append((op, t))
        for (t, i, k, v) in s.net:   # from when to when something is cut
            if v: bad_.append([t, t + 3000 if k == "address" else next((x for x, j, q, u in s.net if x > t and (j, q) == (i, k) and not u), t + 10 ** 7)])
        for h, t in s.sent.items():
            came = min(seen.get(h, [t + 9000])); till = max(t + 100, min(came, t + 9000))
            if any(a < till and b > t - 12000 for a, b in bad_) or not any(a < t - 12000 and b > till for w in D for a, b in opens[w]): continue
            SAVED.append((till - t) / 1000)
            if till - t > 5000: fault(f"{s.tag}: {h}, saved on e, was on no open device after {(till - t) / 1000:.1f} s, and all was whole")
    def end(s):
        if s.e.p.poll() is not None: s.e.up(); s.e.must("wait\tlocked\t9")
        super().end(); t = time.time(); bad = ["not looked"]
        while bad and time.time() - t < 60: bad = s.look(True); bad and time.sleep(.3)
        TOOK.append(time.time() - t); s.ok = s.ok and not bad
        for b in bad[:8]: fault(f"{s.tag}: 60 s after all ways were whole: {b}")
        if s.ok: say("e keeps what it saved itself of", len(s.keeps)); s.did["e keeps its own"] = len(s.keeps)
    # ---- the removal
    def edits(s, y, known, n=2):
        """Shared logins are changed on y, and one is made and shared. known: y knows of the removal."""
        c = [l for l in s.logins if not l.gone and l.shared and not l.asked]
        for l in s.r.sample(c, min(n, len(c))):
            if not y.do(f"seen\t{l.host}\t{l.word}\t20")[0]: fault(f"{s.tag}: {y.w} has not the last {l.host}"); continue
            s.n += 1; word = f"Test-{s.n}!{y.w}r"; s.forbidden.setdefault(l.host, set()).add(word) if known else l.allowed.add(word)
            for go in range(3):
                try: y.must("esc", f"open\t{l.host}", "press\tEdit\t3"); break
                except No as x: say("again:", x, y.do("tree")[1][:300]); s.home_(y); go < 2 or fault(f"{s.tag}: {y.w}: no Edit on the page of {l.host}")
            y.must(f"type\t#2\t{word}", "press\tSave\t20"); l.past.append(l.word); l.word = word; s.shown(y, l)
        s.n += 1; l = Login(f"n{s.n}{y.w}.example", f"Test-{s.n}!{y.w}r"); s.plain(l); s.logins.append(l); y.must("esc", "nav\tadd", f"type\t#0\t{l.host}", "type\t#1\tzed", f"type\t#2\t{l.word}", "press\tSave\t20"); s.shown(y, l)
        if known: s.forbidden[l.host] = {l.word}
        else: l.allowed.add(l.word)
        y.must(f"shares\t{l.host}\ton", "rest\t0.2"); l.shared = True; y.do("esc"); y.do("nav\tback")
    def tries(s, must_not):
        """e saves, if it still thinks that it may."""
        if s.e.p.poll() is not None or "member" not in s.e.do("queued")[1]: return
        s.n += 1; h = f"n{s.n}late.example"
        try: s.saves(h, f"Test-{s.n}!late")
        except No as x: say("e does not save:", x); return
        s.did["e saves after it" if must_not else "e saves, not known by all"] += 1; s.after.append((h, f"Test-{s.n}!late", must_not))
    def removal(s):
        global cut
        r = s.r; cut = g["cut"]; who = list(D); r.shuffle(who); y = s.d[who[0]]; rest = [s.d[w] for w in who[1:]]; how = {z.w: r.choice(["off", "locked", "open"]) for z in rest}; mine = os.environ.get("E") or r.choice(["on", "off", "cut"]); alone = all(h == "off" for h in how.values()) and r.random() < .6 and (M == 2 or len(rest) > 1)
        say(f"{y.w} removes e; the others", how, "e", mine, "then alone" if alone else ""); s.did[f"removed, e {mine}"] += 1; s.after = []; off = lambda z: (z.do("leave\tquit"), z.p.wait(40), setattr(z, "open", False))
        for z in s.d.values(): z.do("esc")
        for z in rest:
            s.did["another " + how[z.w]] += 1
            if how[z.w] == "off": off(z)
            if how[z.w] == "locked": z.must("lock", "wait\tlocked\t20"); z.open = False
        if mine == "off": off(s.e)
        if mine == "cut": cut[48] = 1; time.sleep(1); s.tries(False)
        there = mine == "on"; there and time.sleep(8)   # e has its session with y by then
        knew = s.give(y)[0]; y.must("askremove", "press\tRemove\t5", "rest\t0.3")
        if not knew or s.give(y)[0]: fault(f"{s.tag}: {y.w} removed e; before {knew}, now {s.give(y)}")
        if all(h == "open" for h in how.values()): s.removed = True
        open_ = [z for z in rest if how[z.w] == "open"]; end = time.time() + 20
        while any(s.give(z)[0] for z in open_) and time.time() < end: time.sleep(.1)
        for z in open_:
            if s.give(z)[0]: fault(f"{s.tag}: {z.w}, open, does not know of the removal after 20 s")
        y.do("esc"); y.do("nav\tback"); s.edits(y, True); s.tries(False)
        if alone: off(y)
        if mine == "off": s.e.up(); s.e.must("wait\tlocked\t9")
        cut[48] = 0; time.sleep(4); s.look(); s.tries(False)
        if alone:
            for z in rest: z.p.poll() is None or z.up()   # they open each other, and not by y
            for z in rest: s.unlock(z.w)
            z = rest[0]; say(z.w, "alone:", s.give(z))
            if not s.give(z)[0]: fault(f"{s.tag}: the script: {z.w} knows of it, and nobody told")
            # It has not what y saved last; its own logins alone are changed here, and a new one is made.
            s.edits(z, False, 0); s.tries(False); time.sleep(4); s.look(); s.did["the others alone with e"] += 1
        for z in s.d.values():
            if z is not s.e and not (z.p.poll() is None and z.state()["open"]):
                for _ in range(4):
                    if s.unlock(z.w): break
        end = time.time() + 40; own = [s.d[w] for w in D]
        while any(s.give(z)[0] for z in own) and time.time() < end: time.sleep(.2)
        for z in own:
            if s.give(z)[0]: fault(f"{s.tag}: {z.w} does not know of the removal 40 s after all are open")
        s.removed = True; took = time.time() - end + 40
        for z in own: s.edits(z, True, 1)
        s.tries(True); end = time.time() + 20; left = ["not looked"]
        while left and time.time() < end: time.sleep(1); left = s.finds()
        if left and there: fault(f"{s.tag}: e was there when it was removed, and after 20 s it finds {left[:5]}")
        s.did["e is empty"] += not left
        s.look(); time.sleep(3); end = time.time() + 60; bad = ["not looked"]
        while bad and time.time() < end:
            [(z.do("esc"), s.dump(z, "end")) for z in own]; v = {z.w: s.read(z.w, "end") for z in own}
            for h, w, never in list(s.after):
                # Saved when not all knew: it may be there, once; else not.
                n = [x for x in v["a"]["E"].values() if x["host"] == h and x["deleted"] == "false"]
                if not never and n: l = Login(h, w); s.plain(l, True); s.logins.append(l); s.after.remove((h, w, never)); s.did["of these in the vault"] += 1
            s.waiting = [tuple(x[1:]) for x in v["a"]["P"] if tuple(x[1:]) in s.waiting]; bad = s.wrong(v); bad and time.sleep(1)
        for b in bad[:8]: fault(f"{s.tag}: after the removal: {b}")
        say("the removal is through; all knew after", f"{took:.1f} s"); print(f"{s.tag}: removed: all knew {took:.1f} s after all were open; {dict(sorted((k, v) for k, v in s.did.items() if k.startswith(('removed', 'another', 'the others', 'e saves', 'of these', 'e is'))))}", flush=True)
g["CALM"] = CALM
if __name__ == "__main__":
    try: g["main"](Member)
    finally:
        TOOK and print(f"e had all of it, and no more, after {' '.join(f'{x:.1f}' for x in TOOK)} s"); SAVED.sort()
        SAVED and print(f"saved on e, all whole, shown on an open device: {len(SAVED)}, s: median {SAVED[len(SAVED) // 2]:.2f}, worst {SAVED[-1]:.2f}")
