"""The real libtailcat (the C API the Vulti app calls), server and client, over
the relay `tailcat-peer serve` runs. Arguments: libtailcat.so, serve's file.
Run in ./loopback.sh together with serve (see README.md). Prints no secret."""
import ctypes as C, json, os, sys, threading
lib = C.CDLL(sys.argv[1])
u64, vp = C.c_uint64, C.c_void_p
TCP, region = 1, json.load(open(sys.argv[2]))["region"]
lib.tc_free.argtypes = [vp]

def call(name, *a):
    err = vp()
    st = getattr(lib, name)(*a, C.byref(err))
    if st not in (0, 6):  # TC_OK, TC_EOF
        raise SystemExit("%s: status %d %s" % (name, st, C.string_at(err) if err else ""))
    return st

def text(name, *a):
    out = vp()
    call(name, *a, C.byref(out))
    s = C.string_at(out).decode()
    lib.tc_free(out)
    return s

def handle(name, *a):
    h = u64()
    call(name, *a, C.byref(h))
    return h

def write(conn, data):
    buf, off, n = C.create_string_buffer(data, len(data)), 0, C.c_size_t()
    while off < len(data):
        call("tc_conn_write", conn, u64(0), C.byref(buf, off), C.c_size_t(len(data) - off), C.byref(n))
        off += n.value

def read_all(conn, each):
    buf, n, total = C.create_string_buffer(16384), C.c_size_t(), 0
    while True:
        st = call("tc_conn_read", conn, u64(0), buf, C.c_size_t(16384), C.byref(n))
        each(buf.raw[:n.value]); total += n.value
        if st == 6: return total

print("abi", lib.tc_abi_version())
key = json.loads(text("tc_key_generate"))
print("tc_key_generate fields", sorted(key))
srv = handle("tc_server_new", json.dumps({"key": key["private_key"], "preshared_key": key["preshared_key"], "region": region}).encode())
token = handle("tc_token_new", C.c_int64(30 * 10**9))
call("tc_server_start", srv, token)
ln = {p: handle("tc_server_listen", srv, token, C.c_uint16(p), C.c_int32(TCP)) for p in (47823, 47824)}
info = json.loads(text("tc_info", srv, token))
print("tc_info fields", sorted(info), "address length", len(info["address"]))
print("tc_address_parse fields", sorted(json.loads(text("tc_address_parse", info["address"].encode()))))

def serve():
    c = handle("tc_listener_accept", ln[47823], u64(0))
    print("server read", read_all(c, lambda b: write(c, b)))
    call("tc_conn_close_write", c, u64(0))
threading.Thread(target=serve, daemon=True).start()

cl = handle("tc_client_new", json.dumps({"address": info["address"]}).encode())
conn = handle("tc_client_dial", cl, token, C.c_uint16(47823), C.c_int32(TCP))
data, back = os.urandom(1 << 20), []
def send():
    write(conn, data)
    call("tc_conn_close_write", conn, u64(0))
threading.Thread(target=send, daemon=True).start()
print("client read back", read_all(conn, back.append), "equal", b"".join(back) == data)
print("tc_client_disco_ping fields", sorted(json.loads(text("tc_client_disco_ping", cl, token))))
for h in (conn, cl, srv, token):
    call("tc_close", h)
