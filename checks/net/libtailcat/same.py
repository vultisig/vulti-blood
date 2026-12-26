"""The same calls to the Go library and to Blood's, where nobody answers: status and text have to be the same.
same.py REAL BLOOD    in a namespace with loopback alone (checks/net/tailcat-peer/loopback.sh)"""
import ctypes as C
import json
import re
import sys
import threading
import time

from tc import *

REGION = {"RegionID": 900, "RegionCode": "test", "RegionName": "Test \"é\"", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": 9}]}
KEY = "privkey:" + "18" * 32
PSK = "psk:" + "07" * 32
J = lambda o: json.dumps(o).encode()
SERVER = {"key": KEY, "preshared_key": PSK, "region": REGION}


def hide(x):
    """Handles, and keys made at random."""
    return re.sub("(privkey|nodekey|psk):[0-9a-f]{64}", r"\1:<key>", x) if isinstance(x, str) else x


def calls(l):
    """What each call gave, by name."""
    out = {}

    def put(name, r, keep=False):
        r = list(r)
        if r[0] == OK and isinstance(r[1], int) and len(r) == 2:
            r[1] = "<handle>"
        out[name] = r if keep else [hide(x) for x in r]

    put("abi", [OK, str(l.l.tc_abi_version())])
    for n in (-2, -1, 0, 5):
        put(f"token {n}", l.handle("token_new", C.c_int64(n)))
    put("keys", l.text("key_generate"))

    # Configurations.
    servers = [b"", b"{", b"[]", b"1", b"null", b"{}", b"{} {}", b"{}x", b'{"nope":1}', b'{"Nope\\u0041":1}', b'{"address":"x"}', b'{"KEY":""}',
               b'{"key":"x"}', b'{"key":1}', b'{"key":null}', J({"key": "privkey:" + "0" * 64}), J({"key": KEY[:-1]}), J({"key": KEY.upper()}),
               J({"key": KEY}), J({"key": "privkey:" + "AB" * 32}), J({"preshared_key": "psk:" + "0" * 64}), J({"preshared_key": PSK}),
               J({"preshared_key": "00"}), b'{"udp_idle_timeout":-1}', b'{"udp_idle_timeout":0.5}', b'{"udp_idle_timeout":"1"}',
               b'{"udp_idle_timeout":1e30}', b'{"allowed_clients":["x"]}', b'{"allowed_clients":null}', b'{"allowed_clients":{}}', b'{"allowed_clients":[]}',
               J({"allowed_clients": ["nodekey:" + "05" * 32]}), J({"allowed_clients": ["nodekey:" + "0" * 64]}), b'{"region":{}}', b'{"region":3}',
               b'{"region":{"RegionID":"x"}}', b'{"region_id":1.5}', b'{"region_id":"1"}', J(SERVER)]
    for c in servers:
        put(f"server_new {c[:60]}", l.handle("server_new", c))
    put("server_new NULL", l.handle("server_new", None))
    s, h = l.handle("server_new", J(SERVER))
    server = U64(h)
    put("info before", l.text("info", server, NONE))
    put("start expired", l.plain("server_start", server, l.token(0)))
    put("start", l.plain("server_start", server, NONE))
    put("start again", l.plain("server_start", server, NONE))
    s, info = l.text("info", server, NONE)
    put("info", (s, info), keep=True)
    address = json.loads(info)["address"]
    s, h = l.handle("server_new", J({"region": {"RegionID": 0}}))
    r = l.plain("server_start", U64(h), NONE)
    put("start without a RegionID", (r[0], r[1].split(" in ")[0]))

    # Addresses.
    put("parse", l.text("address_parse", address.encode()), keep=True)
    for a in (b"", b"tc", b"tcxx", b"x", address.encode()[:-3], b"vn" + address.encode()[2:], None):
        put(f"parse {a and a[:4]} {a and len(a)}", l.text("address_parse", a))
    r = l.text("address_resolve", NONE, address.encode(), None)
    put("resolve", (r[0], r[1] == address))
    put("resolve a bad one", l.text("address_resolve", NONE, b"tcxx", b""))
    put("resolve, bad token", l.text("address_resolve", U64(99999), address.encode(), None))
    for c in (b"", b"{}", b'{"address":"tcxx"}', b'{"address":1}', J({"address": address, "key": "x"}), J({"address": address, "psk": ""}),
              J({"address": address}), J({"address": address, "derp_map_url": "http://127.0.0.1:9/"})):
        put(f"client_new {re.sub(b'tc[^x][^\"]*', b'', c)}", l.handle("client_new", c))

    # Listeners.
    for port, network in ((47823, 1), (47823, 1), (47824, 1), (1, 0), (1, 3), (0, 0)):
        r = l.handle("server_listen", server, NONE, port, network)
        put(f"listen {port} {network} {len(out)}", (r[0], None if r[0] == FAILURE else r[1]))
        if port == 47824:
            ln = U64(r[1])
    put("info of a listener", l.text("info", ln, NONE))
    s, h = l.handle("server_listen", server, NONE, 0, 1)
    s, t = l.text("info", U64(h), NONE)
    put("a free port", (s, 1024 < int(json.loads(t)["local_address"].rsplit(":", 1)[1]) < 65536))
    put("close it", l.close(h))
    put("listen after a close", l.handle("server_listen", server, NONE, 47825, 1))

    # Kinds, tokens and handles that are of no use.
    client = U64(l.handle("client_new", J({"address": address, "key": KEY}))[1])
    put("info of a client", l.text("info", client, NONE), keep=True)
    token = l.token()
    expired = l.token(0)
    gone = l.token()
    l.close(gone)
    stopped = l.token()
    put("cancel", l.plain("token_cancel", stopped))
    put("cancel again", l.plain("token_cancel", stopped))
    kinds = {"none": NONE, "unknown": U64(2**63 + 5), "gone": gone, "token": token, "server": server, "listener": ln, "client": client}
    tokens = {"none": NONE, "expired": expired, "cancelled": stopped, "gone": gone, "a server": server}
    for kn, k in kinds.items():
        put(f"cancel {kn}", l.plain("token_cancel", k) if kn != "token" else (OK, None))
        put(f"readable {kn}", l.number("conn_readable", k))
        for tn, t in tokens.items():
            if kn != "client" or tn != "none":
                for f in ("client_ping",):
                    put(f"{f} {kn} {tn}", l.number(f, k, t))
                put(f"disco_ping {kn} {tn}", l.text("client_disco_ping", k, t))
                put(f"dial {kn} {tn}", l.handle("client_dial", k, t, 1, 1))
            if kn != "listener" or tn != "none":
                put(f"accept {kn} {tn}", l.handle("listener_accept", k, t))
            put(f"start {kn} {tn}", l.plain("server_start", k, t))
            put(f"read {kn} {tn}", l.read(k.value, t, 4))
            put(f"write {kn} {tn}", l.write(k.value, t, b"abc"))
            put(f"close_write {kn} {tn}", l.plain("conn_close_write", k, t))
            put(f"info {kn} {tn}", l.text("info", k, t), keep=True)
            put(f"drain {kn} {tn}", l.plain("drain", k, t))
            put(f"allow {kn} {tn}", l.plain("server_allow_client", k, t, ("nodekey:" + "05" * 32).encode()))
    put("dial port 0", l.handle("client_dial", client, NONE, 0, 1))
    put("dial network 0", l.handle("client_dial", client, NONE, 1, 0))
    put("dial network 3", l.handle("client_dial", client, NONE, 1, 3))
    put("allow nonsense", l.plain("server_allow_client", server, NONE, b"x"))
    put("allow zeros", l.plain("server_allow_client", server, NONE, ("nodekey:" + "0" * 64).encode()))

    # NULL.
    e, n = VP(), SZ(7)
    f = l.l
    b = C.create_string_buffer(4)
    put("NULLs", [f.tc_token_new(C.c_int64(-1), None, None), f.tc_server_new(b"{}", None, None), f.tc_info(server, NONE, None, None), f.tc_key_generate(None, None),
                  f.tc_address_parse(b"x", None, None), f.tc_conn_read(server, NONE, b, SZ(4), None, None), f.tc_conn_read(server, NONE, None, SZ(4), C.byref(n), None),
                  n.value, f.tc_conn_write(server, NONE, None, SZ(4), C.byref(n), None), f.tc_conn_read(server, NONE, b, SZ(2**63), C.byref(n), None),
                  f.tc_client_ping(client, NONE, None, None), f.tc_conn_readable(client, None, None), f.tc_server_start(U64(0), NONE, None), f.tc_build_info(None, None), 0])
    f.tc_free(None)

    # Waiting.
    def timed(name, call, meanwhile=None):
        box = []
        t = threading.Thread(target=lambda: box.append(call()))
        began = time.monotonic()
        t.start()
        if meanwhile:
            time.sleep(0.3)
            meanwhile()
        t.join(20)
        took = time.monotonic() - began
        put(name, [*box[0], round(took, 1) if took > 0.05 else 0])

    timed("accept for 0.4 s", lambda: l.handle("listener_accept", ln, l.token(0.4)))
    t = l.token()
    timed("accept, cancelled", lambda: l.handle("listener_accept", ln, t), lambda: l.plain("token_cancel", t))
    t2 = l.token()
    timed("accept, its token closed", lambda: l.handle("listener_accept", ln, t2), lambda: l.close(t2))
    timed("dial for 0.4 s", lambda: l.handle("client_dial", client, l.token(0.4), 1, 1))
    timed("accept, the listener closed", lambda: l.handle("listener_accept", ln, NONE), lambda: l.close(ln))
    put("close a listener again", l.close(ln))
    timed("dial, the client closed", lambda: l.handle("client_dial", client, NONE, 1, 1), lambda: l.close(client))
    s, h = l.handle("server_listen", server, NONE, 47830, 1)
    timed("accept, the server closed", lambda: l.handle("listener_accept", U64(h), NONE), lambda: l.close(server))
    put("a listener whose server is closed", l.close(h))
    put("close the server again", l.close(server))
    put("close none", l.close(NONE))
    return out


real, blood = calls(Lib(sys.argv[1])), calls(Lib(sys.argv[2]))
assert real.keys() == blood.keys()
bad = [k for k in real if real[k] != blood[k]]
show = lambda r: str([re.sub("(privkey|psk):[0-9a-f]{64}|tc[0-9A-Za-z_-]{60,}", "<secret>", x) if isinstance(x, str) else x for x in r])
for k in bad:
    print(f"DIFFERS  {k}\n    Go     {show(real[k])}\n    Blood  {show(blood[k])}")
print(f"{len(real) - len(bad)} of {len(real)} calls the same")
sys.exit(bool(bad))
