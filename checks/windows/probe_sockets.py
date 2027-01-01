"""Which way finds the UDP sockets of another process, and shuts them? A child with two UDP sockets and a TCP one; each way is told."""
import ctypes, socket, subprocess, sys, time
from ctypes import wintypes as W
if sys.argv[1:] == ["child"]:
    a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); a.bind(("0.0.0.0", 0)); b = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM); b.bind(("::", 0)); t = socket.create_server(("127.0.0.1", 0))
    a.setblocking(False); print("up", a.fileno(), b.fileno(), t.fileno(), flush=True); sys.stdin.readline()
    try: print("a read says", a.recvfrom(100), flush=True)
    except OSError as e: print("a read says", e.winerror, flush=True)
    sys.exit()
p = subprocess.Popen([sys.executable, __file__, "child"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); print("the child:", p.stdout.readline().strip(), "pid", p.pid)
K, S, N = ctypes.WinDLL("kernel32", use_last_error=True), ctypes.WinDLL("ws2_32", use_last_error=True), ctypes.WinDLL("ntdll"); me = K.GetCurrentProcess; me.restype = W.HANDLE
K.DuplicateHandle.argtypes = [W.HANDLE, W.HANDLE, W.HANDLE, ctypes.POINTER(W.HANDLE), W.DWORD, W.BOOL, W.DWORD]; K.CloseHandle.argtypes = [W.HANDLE]
S.getsockopt.argtypes = [ctypes.c_size_t, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]; S.shutdown.argtypes = [ctypes.c_size_t, ctypes.c_int]; S.getsockname.argtypes = [ctypes.c_size_t, ctypes.c_void_p, ctypes.c_void_p]; N.NtQueryObject.argtypes = [W.HANDLE, ctypes.c_int, ctypes.c_void_p, W.ULONG, ctypes.c_void_p]
got = {}; udp = []; n = 0
for pid_handle in (int(p._handle),):
    for v in range(4, 8192, 4):
        h = W.HANDLE(); ctypes.set_last_error(0)
        if not K.DuplicateHandle(pid_handle, v, me(), ctypes.byref(h), 0, False, 2): got[("dup", ctypes.get_last_error())] = got.get(("dup", ctypes.get_last_error()), 0) + 1; continue
        n += 1; b = ctypes.create_string_buffer(2048); N.NtQueryObject(h, 2, b, 2048, None); kind = ctypes.wstring_at(ctypes.c_void_p.from_buffer(b, 8).value or 0) if ctypes.c_void_p.from_buffer(b, 8).value else "?"
        name = ""
        if kind == "File" and K.GetFileType(h) != 3 or kind == "File":
            r = N.NtQueryObject(h, 1, b, 2048, None) if K.GetFileType(h) == 3 else -1; x = ctypes.c_void_p.from_buffer(b, 8).value; name = ctypes.wstring_at(x) if r == 0 and x else ""
        k, size = ctypes.c_int(0), ctypes.c_int(4); r = S.getsockopt(h.value, 0xffff, 0x1008, ctypes.byref(k), ctypes.byref(size)); e = S.WSAGetLastError()
        if "Afd" in name or r == 0: a = ctypes.create_string_buffer(128); l = ctypes.c_int(128); q = S.getsockname(h.value, a, ctypes.byref(l)); print(f"handle {v}: {kind} {name}; getsockopt {r} type {k.value} error {e if r else 0}; getsockname {q} {S.WSAGetLastError() if q else a.raw[:8].hex()}")
        if r == 0 and k.value == 2: udp.append(h.value)
        else: K.CloseHandle(h)
print(n, "handles copied;", got, "; UDP:", len(udp))
for h in udp: print("shutdown says", S.shutdown(h, 2), S.WSAGetLastError())
print(p.communicate("\n")[0])
