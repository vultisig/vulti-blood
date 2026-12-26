"""tailcat.h's functions by ctypes, for either library."""
import ctypes as C

U64, VP, SZ = C.c_uint64, C.c_void_p, C.c_size_t
OK, INVALID, CLOSED, TIMEOUT, CANCELLED, FAILURE, EOF = range(7)


class Lib:
    def __init__(self, path):
        self.l = l = C.CDLL(path)
        l.tc_free.argtypes = [VP]
        for n in ("client_dial", "server_listen"):
            getattr(l, "tc_" + n).argtypes = [U64, U64, C.c_uint16, C.c_int32, VP, VP]

    def _end(self, s, e):
        text = None
        if e.value:
            text = C.string_at(e.value).decode()
            self.l.tc_free(e)
        return s, text

    def plain(self, name, *a):
        """(status, message)"""
        e = VP()
        return self._end(getattr(self.l, "tc_" + name)(*a, C.byref(e)), e)

    def handle(self, name, *a):
        """(status, handle or message)"""
        h, e = U64(7), VP()
        s, t = self._end(getattr(self.l, "tc_" + name)(*a, C.byref(h), C.byref(e)), e)
        assert (h.value != 0) == (s == OK) == (t is None), (name, s, h.value, t)
        return s, h.value if s == OK else t

    def text(self, name, *a):
        """(status, what was asked for or message)"""
        o, e = VP(7), VP()
        s, t = self._end(getattr(self.l, "tc_" + name)(*a, C.byref(o), C.byref(e)), e)
        assert bool(o.value) == (s == OK) == (t is None), (name, s, o.value, t)
        if s != OK:
            return s, t
        r = C.string_at(o.value).decode()
        self.l.tc_free(o)
        return s, r

    def token(self, seconds=None):
        s, h = self.handle("token_new", C.c_int64(-1 if seconds is None else int(seconds * 1e9)))
        assert s == OK, h
        return U64(h)

    def close(self, h):
        return self.plain("close", U64(h) if isinstance(h, int) else h)

    def number(self, name, *a):
        n, e = C.c_int32(7), VP()
        s, t = self._end(getattr(self.l, "tc_" + name)(*a, C.byref(n), C.byref(e)), e)
        return s, n.value, t

    def read(self, h, token, size):
        b, n, e = C.create_string_buffer(size or 1), SZ(7), VP()
        s, t = self._end(self.l.tc_conn_read(U64(h), token, b, SZ(size), C.byref(n), C.byref(e)), e)
        return s, b.raw[: n.value], t

    def write(self, h, token, data):
        n, e = SZ(7), VP()
        s, t = self._end(self.l.tc_conn_write(U64(h), token, data, SZ(len(data)), C.byref(n), C.byref(e)), e)
        return s, n.value, t

    def write_all(self, h, token, data):
        k = 0
        while k < len(data):
            s, n, t = self.write(h, token, data[k:])
            k += n
            if s != OK:
                return s, k, t
        return OK, k, None

    def read_all(self, h, token, size):
        out = bytearray()
        while len(out) < size:
            s, b, t = self.read(h, token, min(size - len(out), 65536))
            out += b
            if s != OK:
                return s, bytes(out), t
        return OK, bytes(out), None


NONE = U64(0)
