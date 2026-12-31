#!/usr/bin/env python3
"""Two homes and the internet between them, on this machine alone: network namespaces joined by veth pairs (rtnetlink, as there may be
no `ip`), each home behind a router that lets in only what was asked for (nftables). Needs root.

    netlab.py nat|hard|open|noudp|lossy|cone|A-B COMMAND_IN_THE_MIDDLE -- COMMAND_IN_HOME_A -- COMMAND_IN_HOME_B

middle 198.51.100.1 - router A 198.51.100.2, 10.1.0.1 - home A 10.1.0.2
                    - router B 198.51.100.6, 10.2.0.1 - home B 10.2.0.2
nat: a router keeps a port for every destination, as most do; hard: another port for each, by chance; noudp: no UDP goes through;
cone: as nat, but what comes for a port is let in from anybody, as some home routers do; A-B: one of these for home A's router, one for B's (cone-hard);
lossy: as nat, and each router loses 3 of 100 packets each way;
open: no address translation, and nothing kept out. Ends with B's status, and ends the others then."""
import ctypes
import os
import signal
import socket
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from netlink import attr, default, nl, up, veth

libc = ctypes.CDLL(None, use_errno=True)
NEWNET = 0x40000000


class Place:
    """A process that holds a namespace, and does there what it is told."""

    def __init__(self):
        (self.r, w), (r, self.w) = os.pipe(), os.pipe()
        self.pid = os.fork()
        if self.pid == 0:
            os.close(self.r), os.close(self.w)
            if libc.unshare(NEWNET):
                os._exit(1)
            os.write(w, b"k")
            os.read(r, 1)
            os._exit(0)
        os.close(w), os.close(r)
        assert os.read(self.r, 1) == b"k"

    def do(self, f):
        """Runs f there, in a process of its own."""
        pid = os.fork()
        if pid == 0:
            try:
                fd = os.open(f"/proc/{self.pid}/ns/net", os.O_RDONLY)
                if libc.setns(fd, NEWNET):
                    raise OSError(ctypes.get_errno(), "setns")
                f()
                os._exit(0)
            except BaseException as e:
                print("netlab:", e, file=sys.stderr, flush=True)
                os._exit(1)
        return pid

    def run(self, f):
        if os.waitpid(self.do(f), 0)[1]:
            sys.exit("netlab: cannot build the networks here")


mode, rest = sys.argv[1], sys.argv[2:]
cut = [i for i, x in enumerate(rest) if x == "--"]
middle, in_a, in_b = rest[: cut[0]], rest[cut[0] + 1 : cut[1]], rest[cut[1] + 1 :]
world, ra, rb, a, b = [Place() for _ in range(5)]


def rules(mode, home):
    open("/proc/sys/net/ipv4/ip_forward", "w").write("1")
    if mode == "open":
        return
    text = ["table ip r {", "chain f {", "type filter hook forward priority 0"]
    if mode == "noudp":
        text.append("meta l4proto udp drop")
    if mode == "lossy":
        text.append("numgen random mod 100 < 3 drop")
    # What nobody asked for is dropped, as routers do: taken in, it would hold the port against the answer.
    if mode == "cone":
        text.append('iifname "wan" ct status dnat accept')
    text += ['iifname "wan" ct state established,related accept', 'iifname "wan" drop', "}",
             "chain i {", "type filter hook input priority 0", 'iifname "wan" ct state established,related accept', 'iifname "wan" drop', "}", *(["chain o {", "type nat hook prerouting priority -100", f'iifname "wan" udp dport 1024-65535 dnat to {home}', "}"] if mode == "cone" else []), "chain n {", "type nat hook postrouting priority 100",
             'oifname "wan" masquerade' + (" fully-random" if mode == "hard" else ""), "}", "}", ""]
    subprocess.run(["nft", "-f", "-"], input="\n".join(text).encode(), check=True)


for r, home, n in ((ra, a, 1), (rb, b, 2)):
    out, inn = f"198.51.100.{4 * n - 2}", f"10.{n}.0"
    world.run(lambda: veth(f"m{n}", "wan", r.pid))
    r.run(lambda: veth("lan", "eth", home.pid))
    # The middle has an address of its own on each link, and 198.51.100.1 is the first.
    world.run(lambda: (up("lo"), up(f"m{n}", f"198.51.100.{4 * n - 3}", 30)))
    r.run(lambda: (up("lo"), up("wan", out, 30), up("lan", f"{inn}.1", 24), default(f"198.51.100.{4 * n - 3}"), rules(mode.split("-")[n - 1] if "-" in mode else mode, f"{inn}.2")))
    home.run(lambda: (up("lo"), up("eth", f"{inn}.2", 24), default(f"{inn}.1")))
world.run(lambda: open("/proc/sys/net/ipv4/ip_forward", "w").write("1"))
if mode == "open":
    # Someone has to know the way home then.
    def ways():
        for n in (1, 2):
            nl(24, 0x400 | 0x200, struct.pack("=BBBBBBBBI", socket.AF_INET, 24, 0, 0, 254, 3, 0, 1, 0) + attr(1, socket.inet_aton(f"10.{n}.0.0")) + attr(5, socket.inet_aton(f"198.51.100.{4 * n - 2}")))
    world.run(ways)


def start(place, cmd):
    return place.do(lambda: (os.setsid(), os.execvp(cmd[0], cmd)))


others = [start(world, middle), start(a, in_a)]
status = os.waitpid(start(b, in_b), 0)[1]
for pid in others:
    try:
        os.killpg(pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
for p in (world, ra, rb, a, b):
    os.write(p.w, b"x")
sys.exit(os.waitstatus_to_exitcode(status) != 0)
