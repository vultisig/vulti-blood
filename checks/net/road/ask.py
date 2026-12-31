"""From a person's ask to a session with the device it is for, by the relay alone: ask.py GO.so ROAD RELAY_JSON MS [CASE ...] (../libtailcat/live.sh ... with python3)
MS: a round trip to the relay. An ask is `auto` with `hurry`. Times in seconds, from the ask to `met` on the asking side."""
import os
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.argv, rest = [sys.argv[0], *sys.argv[1:4]], sys.argv[4:]
os.environ["ROAD_ONLY"] = "none"
src = (HERE / "road.py").read_text()
exec(compile(src[:src.index("\ntodo = dict(")], "road.py", "exec"))
code = (HERE / "../libtailcat/dialtime.py").read_text()
exec("import collections\nimport socket\n" + code[code.index("dead = set()"):code.index("def host(l, ln)")])
MS = int(rest[0])
open("slow.json", "w").write(json.dumps(region(proxy(MS / 2000))))


def pair():
    """A host whose address is kept by a guest; the host's identity can come back."""
    h = Road("tr", "Phone", area="slow.json")
    h.address()
    h("identity phone-id")
    h("auto 1 0 1 0")
    g = Road("tr", "Mac", area="slow.json")
    return h, g


def again(h):
    """The same device once more."""
    n = Road("tr", "Phone", identity="phone-id", area="slow.json")
    n("auto 1 0 1 0")
    return n


def wait(g, began, most=70000):
    m = g(f"met {most}")
    return round(time.monotonic() - began, 2) if m.startswith("met") else None


def drop(g):
    """The session of before is let go."""
    g("keep")


def idle():
    h, g = pair()
    time.sleep(2)
    a = h.address_file
    t = time.monotonic()
    g(f"auto 0 1 1 0 2:{a}")
    first = wait(g, t)
    drop(g)
    time.sleep(7)
    t = time.monotonic()
    g(f"auto 0 1 1 1 2:{a}")
    out = first, wait(g, t)
    h.end(), g.end()
    return "a new round; then an ask with no session, nothing under way", out


def soon(waits=False):
    h, g = pair()
    time.sleep(2)
    a = h.address_file
    g(f"auto 0 1 1 1 2:{a}")
    g("met 9000")
    if not waits:
        g(f"auto 0 1 1 0 2:{a}")
    drop(g)
    t = time.monotonic()
    if not waits:
        time.sleep(0.5)
        t = time.monotonic()
        g(f"auto 0 1 1 1 2:{a}"), g(f"auto 0 1 1 0 2:{a}")
    out = wait(g, t)
    h.end(), g.end()
    return "the session ends and somebody waits all the time" if waits else "a second ask right after the first one's session ended", out


def away(back):
    h, g = pair()
    a = h.address_file
    time.sleep(1)
    h.end()
    g(f"auto 0 1 1 1 2:{a}")   # dialled in vain
    time.sleep(back)
    h2 = again(h)
    up = time.monotonic()
    time.sleep(1)
    t = time.monotonic()
    g(f"auto 0 1 1 1 2:{a}"), g(f"auto 0 1 1 0 2:{a}")
    out = wait(g, t)
    h2.end(), g.end()
    return f"the device comes to its relay {back} s after a dial began, and is asked a second later", out


def asleep():
    h, g = pair()
    a = h.address_file
    time.sleep(1)
    h.p.send_signal(signal.SIGSTOP)
    g(f"auto 0 1 1 1 2:{a}")
    time.sleep(4)
    h.p.send_signal(signal.SIGCONT)
    t = time.monotonic()
    g(f"auto 0 1 1 1 2:{a}"), g(f"auto 0 1 1 0 2:{a}")
    out = wait(g, t)
    h.end(), g.end()
    return "the device slept and woke 4 s after a dial began, and is asked", out


def stale(told):
    """As an iPhone that comes back from a sleep: its connection to the relay is dead and says nothing. `told`: the app says that it woke."""
    h, g = pair()
    a = h.address_file
    time.sleep(1)
    hole()
    time.sleep(1)
    if told:
        h("woke")
    t = time.monotonic()
    g(f"auto 0 1 1 1 2:{a}"), g(f"auto 0 1 1 0 2:{a}")
    out = wait(g, t, 200000)
    h.end(), g.end()
    return f"the device's connection to its relay is silently dead, {'and its app says that it woke' if told else 'and nobody says so'}", out


def back(after, slept=False):
    """The device is out of reach when it is asked, and comes back so long after that. The time is from its coming back. ASK_ONCE: the app says once that somebody waits, as it did."""
    h, g = pair()
    a = h.address_file
    time.sleep(1)
    if slept:
        hole()
        h.p.send_signal(signal.SIGSTOP)
    else:
        h.end()
    g(f"auto 0 1 1 1 2:{a}")
    if os.environ.get("ASK_ONCE"):
        g(f"auto 0 1 1 0 2:{a}")
    time.sleep(after)
    t = time.monotonic()
    if slept:
        h.p.send_signal(signal.SIGCONT)
        h("woke")
    else:
        h = again(h)
    out = wait(g, t)
    h.end(), g.end()
    return f"the device {'sleeps, its connections dead,' if slept else 'is off'} when it is asked, and is back {after} s later", out


cases = dict(**{f"{n}{s}": (lambda n=n, s=s: back(s, n == "slept")) for n in ("back", "slept") for s in range(26, 38)}, stale=lambda: stale(False), woke=lambda: stale(True), idle=idle, soon=soon, ended=lambda: soon(True), away1=lambda: away(1), away4=lambda: away(4), away7=lambda: away(7), asleep=asleep)
for c in rest[1:] or cases:
    print(f"{MS:4} ms  {c:8} {cases[c]()}", flush=True)
os._exit(0)
