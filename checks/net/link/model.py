"""When a link asks again for what the first sketches hid (vulti's Link.swift, checkFingerprints): the rule of today, 1 s of quiet looked at every second, beside the one of
reports/net/relay-choice/Link.swift.patch, which waits for nothing but the other side's word. A model: made devices, no app code, no crypto.  model.py [ROUNDS]
Prints for each distance how long until both hold the same, and how many sketches that took."""
import heapq
import random
import statistics
import sys

TICK = 1000.0


class Side:
    def __init__(s, w, has, new):
        s.w, s.has, s.new, s.phase = w, set(has), new, w.r.uniform(0, TICK)
        s.told = s.theirs = None
        s.asked_for, s.moved, s.unsettled, s.got = set(), -1e9, False, set()
        s.sent_since, s.answers_due, s.sketches, s.inbox, s.free = False, 0, 0, 0, 0.0

    def fp(s):
        return frozenset(s.has)

    def sketch(s):
        s.sketches += 1
        s.answers_due += 1
        s.told = s.fp()
        # Under this salt some records are hidden from the other side: it takes them for held here.
        s.send("sketch", (s.fp(), {x for x in range(s.w.n) if s.w.r.random() < s.w.hide}))

    def send(s, kind, x):
        s.w.later(s.w.now + s.w.way, lambda: s.other.arrived(kind, x))

    def arrived(s, kind, x):
        # Read one after another, half a millisecond each.
        s.inbox += 1
        s.free = max(s.free, s.w.now) + 0.5
        s.w.later(s.free, lambda: s.take(kind, x))

    def deltas(s, xs):
        # At least one, though there be nothing in it.
        for i in range(0, max(len(xs), 1), 100):
            s.moved, s.sent_since = s.w.now, s.sent_since or bool(xs)
            s.send("delta", set(xs[i:i + 100]))

    def take(s, kind, x):
        s.inbox -= 1
        look = False
        if kind == "sketch":
            theirs, hidden = x
            s.theirs = theirs
            s.deltas(sorted(s.fp() - theirs - hidden))
            s.told = s.fp()
            s.send("fp", s.told)
        elif kind == "fp":
            s.theirs = x
            # The one that ends an answer was told before what this side sent came there.
            if s.answers_due:
                s.answers_due -= 1
            else:
                s.sent_since = False
            look = True
        elif kind == "delta":
            s.moved, s.unsettled = s.w.now, True
            s.got |= x
        if s.inbox == 0 and s.unsettled:
            s.has |= s.got
            s.got, s.unsettled, look = set(), False, True
        if s.new and look:
            s.check()

    def check(s):
        if s.unsettled or s.inbox:
            return
        mine = s.fp()
        if s.told != mine:
            s.told = mine
            s.send("fp", mine)
        quiet = s.w.now - s.moved >= 1000
        if s.theirs is None or s.theirs == mine or not (quiet or s.new and not s.sent_since):
            return
        if (mine, s.theirs) in s.asked_for:
            return
        s.asked_for = {(mine, s.theirs)}
        s.sketch()


class World:
    def __init__(w, seed, way, hide, new_a, new_b, n=1000):
        w.r, w.way, w.hide, w.n, w.now, w.q, w.k = random.Random(seed), way, hide, n, 0.0, [], 0
        held = [w.r.random() for _ in range(n)]
        kind = w.r.choice(("empty", "both", "few"))
        a = range(n) if kind == "empty" else [i for i in range(n) if held[i] < (0.7 if kind == "both" else 0.995)]
        b = [] if kind == "empty" else [i for i in range(n) if held[i] > (0.3 if kind == "both" else 0.005)]
        w.a, w.b = Side(w, a, new_a), Side(w, b, new_b)
        w.a.other, w.b.other = w.b, w.a
        w.all = w.a.fp() | w.b.fp()

    def later(w, at, f):
        w.k += 1
        heapq.heappush(w.q, (at, w.k, f))

    def tick(w, s):
        s.check()
        w.later(w.now + TICK, lambda: w.tick(s))

    def run(w):
        for s in (w.a, w.b):
            w.later(s.phase + 200, lambda s=s: w.tick(s))
            s.sketch()
        done = None
        while w.q and w.now < 60_000:
            w.now, _, f = heapq.heappop(w.q)
            f()
            if done is None and w.a.fp() == w.b.fp() == w.all:
                done = w.now
            if done is not None and w.now > done + 5000:
                break
        return done, w.a.sketches + w.b.sketches


rounds = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
bad = 0
for way in (0.5, 20, 150, 400):
    for hide in (0.0, 1 / 4096):
        for what, na, nb in (("today", 0, 0), ("new", 1, 1), ("new with an old one", 1, 0)):
            r = [World(k, way, hide, na, nb).run() for k in range(rounds)]
            lost = sum(x[0] is None for x in r)
            bad += lost
            t = sorted(x[0] for x in r if x[0] is not None)
            print(f"{way:5} ms one way, {'nothing' if not hide else 'some'} hidden, {what:20} median {statistics.median(t):6.0f}  slowest tenth {t[len(t) * 9 // 10]:6.0f} ms, sketches {statistics.mean(x[1] for x in r):.2f}, at most {max(x[1] for x in r)}, never equal {lost}")
sys.exit(bad != 0)
