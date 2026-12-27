# The port's C functions, for the checks.
import ctypes as C
import numpy as np
P, Z, U = C.c_void_p, C.c_size_t, C.c_uint64
def p(a): return a.ctypes.data, a.size
class Port:
    def __init__(self, path):
        self.l = C.CDLL(path); self.out = np.zeros(1 << 16, "u1")
        for n, t in (("read", [U, P, Z, U, U, U, P, Z]), ("timed", [U, P, Z, U, U, U, P, Z]), ("qr_text", [P, Z, U, P, Z]), ("pdf_text", [P, Z, U, P, Z, P, Z]), ("qr_mend", [P, Z, U]), ("draw", [P, Z, U, U, P, Z])):
            f = getattr(self.l, "vb_zxing_" + n); f.argtypes = t; f.restype = C.c_int64; setattr(self, "_" + n, f)
    def _t(self, n):
        c = self.l.blood_last_trap_code()
        if c: f = self.l.blood_last_trap_msg; f.restype = C.c_char_p; raise SystemExit(f"TRAP {c} {f()}")
        return None if n == -1 else n if n < 0 else self.out[:n].tobytes()
    def read(self, k, px, w, h):
        px = np.ascontiguousarray(px[1::4]) if k == 0 else px; return self._t(self._read(k, *p(px), w, w, h, *p(self.out)))
    def timed(self, k, px, w, h, n):
        t = np.zeros(n, "u8"); px = np.ascontiguousarray(px[1::4]) if k == 0 else px; self._timed(k, *p(px), w, w, h, *p(t)); self._t(0); return t
    def qr_text(self, d, v): return self._t(self._qr_text(*p(d), v, *p(self.out)))
    def pdf_text(self, w, c, m): return self._t(self._pdf_text(*p(w), c, *p(m), *p(self.out)))
    def qr_mend(self, w, c): n = self._qr_mend(*p(w), c); self._t(0); return n
    def draw(self, t, level, way):
        t = np.frombuffer(t + b"\0", "u1")[:-1]; n = self._draw(*p(t), level, way, *p(self.out)); self._t(0); return n, self.out[:n * n].tobytes()
