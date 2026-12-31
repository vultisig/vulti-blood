"""The addresses this device tells the other one, ours against Go's own function: ends.py GO_TOOL BLOOD_TOOL SYSTEM.so CASES. Made-up interfaces, by a seed."""
import os
import random
import subprocess
import sys

go, blood, system, n = sys.argv[1], sys.argv[2], os.path.abspath(sys.argv[3]), int(sys.argv[4])
r = random.Random(18)
NAMES = ["lo", "lo0", "en0", "en1", "eth0", "utun3", "rmnet_data0", "pdp_ip0", "ztabcdef", "z", "wt0", "wt01", "bridge100", "awdl0"]
HEADS = ["2001:db8:1:1:", "2001:db8:1:2:", "2a02:1:", "fe80::", "febf::", "fec0::", "fd12:3456:", "fc00::", "fd7a:115c:a1e0:", "fd7a:115c:a1e1:", "64:ff9b::"]


def four():
    a = r.choice(["10.0.0.", "192.168.1.", "172.16.5.", "127.0.0.", "127.9.9.", "169.254.3.", "169.253.3.", "100.64.0.", "100.127.255.", "100.115.92.", "100.115.93.", "100.115.94.", "100.128.0.", "100.63.0.", "203.0.113."])
    return f"{a}{r.randrange(1, 255)}/{r.choice([8, 16, 20, 24, 24, 24, 32])}"


def six():
    if r.random() < 0.08:
        return "::1/128"
    h = r.choice(HEADS)
    tail = ":".join(f"{r.randrange(1, 65536):x}" for _ in range(8 - len(h.replace("::", ":").strip(":").split(":")) - ("::" in h)))
    return f"{h}{tail}/{r.choice([48, 60, 64, 64, 64, 64, 128])}"


cases = []
for _ in range(n):
    flags = {x: (r.random() < 0.85) | (8 if x.startswith("lo") or r.random() < 0.05 else 0) | r.choice([0, 0x40, 0x1000]) for x in NAMES}
    few = r.sample(NAMES, r.randrange(1, 6))
    cases.append("".join(f"{x} {flags[x]} {four() if r.random() < 0.3 else six()}\n" for x in (r.choice(few) for _ in range(r.randrange(1, 14)))))
import ipaddress
import struct


def table(case):
    """What the kernel of an Apple system says of these: an RTM_IFINFO for each interface, an RTM_NEWADDR for each address."""
    out, index = b"", {}
    pad = lambda b: b + bytes(-len(b) % 4)
    lines = [l.split() for l in case.splitlines()]
    for name, flags, _ in lines:
        if name not in index:
            index[name] = len(index) + r.randrange(1, 4) * 100
            dl = struct.pack("<BBHBBBB", 20, 18, index[name], 6, len(name), 6, 0) + name.encode() + b"\2\0\0\0\0\1"
            dl = bytes([max(20, len(dl))]) + dl[1:].ljust(19, b"\0")
            body = pad(dl)
            out += struct.pack("<HBBiiHH", 0x70 + len(body), 5, 0x0E, 0x10, int(flags), index[name], 0).ljust(0x70, b"\x55") + body
        if r.random() < 0.2:
            out += struct.pack("<HBB", 24, 5, 0x0F).ljust(24, b"\7")
    for name, _, at in lines:
        n = ipaddress.ip_interface(at)
        if n.version == 4:
            ip = struct.pack("<BBH4s8x", 16, 2, 0, n.ip.packed)
            mask = struct.pack("<BBH4s8x", 16, 2, 0, n.netmask.packed)
            if r.random() < 0.6:
                mask = mask[:8].rstrip(b"\0")
                mask = bytes([len(mask), r.choice([0, 2, 255])]) + mask[2:]
        else:
            ip = struct.pack("<BBHI16sI", 28, 30, 0, 0, n.ip.packed, r.choice([0, 4]))
            mask = struct.pack("<BBHI16sI", 28, r.choice([30, 30, 0, 255]), 0, 0, n.netmask.packed, 0)
        # RTA_NETMASK, RTA_IFP, RTA_IFA, RTA_BRD
        which, body = 0x24, pad(mask)
        if r.random() < 0.3:
            which, body = which | 0x10, body + pad(struct.pack("<BBHBBBB", 20, 18, index[name], 6, 0, 0, 0).ljust(20, b"\0"))
        body += pad(ip)
        if n.version == 4 and r.random() < 0.5:
            which, body = which | 0x80, body + struct.pack("<BBH4s8x", 16, 2, 0, b"\xff" * 4)
        out += struct.pack("<HBBiiHHi", 0x14 + len(body), 5, 0x0C, which, r.choice([0, 1, 0x800]), index[name], 0, 0) + body
    return out


def proc(case):
    """/proc/net/if_inet6 of these: IPv6 alone, and of what is up."""
    at = [(l.split()[0], int(l.split()[1]), ipaddress.ip_interface(l.split()[2])) for l in case.splitlines()]
    return ";".join(f"{a.ip.packed.hex()} {i:02x} {a.network.prefixlen:02x} 00 80 {n:>8}" for i, (n, f, a) in enumerate(at) if a.version == 6 and f & 1)


bad = 0


def check(what, want, got, cases):
    global bad
    wrong = [i for i in range(n) if i >= len(got) or i >= len(want) or sorted(got[i].split()) != want[i].split()]
    bad += bool(wrong) or len(want) != n
    print(f"{'FAILED ' if wrong or len(want) != n else 'ok     '} {what}: {n - len(wrong)} of {n} made-up systems tell the same as Go; {sum(len(x.split()) for x in want)} addresses, {sum(not x for x in want)} with none", flush=True)
    for i in wrong[:2]:
        print(cases[i], "Go   ", want[i] if i < len(want) else "", "\n Blood", got[i] if i < len(got) else "")


def run(*a, **env):
    return subprocess.run(a, capture_output=True, text=True, check=True, env={**os.environ, **env}).stdout.split("\n")[:-1]


open("cases.txt", "w").write("\n".join(cases))
check("getifaddrs, the C library", run(go, "text", "cases.txt"), run(blood, "c", str(n), LD_PRELOAD=system, ENDS_FILE="cases.txt"), cases)
open("tables.txt", "w").write("".join(table(c).hex() + "\n" for c in cases))
check("the table of Apple's systems", run(go, "table", "tables.txt"), run(blood, "table", "tables.txt"), cases)
# A loopback interface has one name on Linux, and an interface that is down is not in the file.
some = []
for c in cases:
    kept = [f"{l.split()[0]} {int(l.split()[1]) & ~8 | (8 if l.split()[0] == 'lo' else 0)} {l.split()[2]}" for l in c.splitlines() if ":" in l]
    some.append("\n".join(kept or ["lo 9 ::1/128"]) + "\n")
open("six.txt", "w").write("\n".join(some))
open("proc.txt", "w").write("".join(proc(c) + "\n" for c in some))
check("/proc/net/if_inet6", run(go, "text", "six.txt"), run(blood, "proc", "proc.txt"), some)
sys.exit(bool(bad))
