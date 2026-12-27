"""Links, addresses and routes by rtnetlink, for netlab.py and homes.py: there may be no `ip`."""
import os
import socket
import struct


def nl(kind, flags, body):
    """One rtnetlink request, answered or refused."""
    s = socket.socket(socket.AF_NETLINK, socket.SOCK_RAW, 0)
    s.bind((0, 0))
    s.send(struct.pack("=IHHII", 16 + len(body), kind, flags | 1 | 4, 1, 0) + body)
    r = s.recv(65536)
    err = struct.unpack_from("=i", r, 16)[0]
    s.close()
    if err:
        raise OSError(-err, f"netlink {kind}: {os.strerror(-err)}")


def attr(kind, data):
    return struct.pack("=HH", 4 + len(data), kind) + data + bytes(-len(data) % 4)


def veth(name, peer, pid):
    """A pair: `name` here, `peer` in the namespace of process `pid`."""
    info = attr(1, struct.pack("=BxHiII", 0, 0, 0, 0, 0) + attr(3, peer.encode() + b"\0") + attr(19, struct.pack("=I", pid)))
    body = struct.pack("=BxHiII", 0, 0, 0, 0, 0) + attr(3, name.encode() + b"\0") + attr(18, attr(1, b"veth") + attr(2, info))
    nl(16, 0x400 | 0x200, body)


def up(name, address=None, bits=0):
    i = socket.if_nametoindex(name)
    nl(16, 0, struct.pack("=BxHiII", 0, 0, i, 1, 1))
    if address:
        a = socket.inet_aton(address)
        nl(20, 0x400 | 0x200, struct.pack("=BBBBi", socket.AF_INET, bits, 0, 0, i) + attr(2, a) + attr(1, a))


def default(via):
    nl(24, 0x400 | 0x200, struct.pack("=BBBBBBBBI", socket.AF_INET, 0, 0, 0, 254, 3, 0, 1, 0) + attr(5, socket.inet_aton(via)))


def forget(name, address, bits):
    a = socket.inet_aton(address)
    nl(21, 0, struct.pack("=BBBBi", socket.AF_INET, bits, 0, 0, socket.if_nametoindex(name)) + attr(2, a) + attr(1, a))


def route_of(net, bits):
    """The body of a route to `net` by loopback, for `nl` 24 (new) and 25 (gone)."""
    return struct.pack("=BBBBBBBBI", socket.AF_INET, bits, 0, 0, 254, 3, 253, 1, 0) + attr(1, socket.inet_aton(net)) + attr(4, struct.pack("=I", socket.if_nametoindex("lo")))
