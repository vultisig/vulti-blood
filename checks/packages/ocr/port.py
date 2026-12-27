# The port's C functions, for the checks.
import ctypes as C, os
import numpy as np
P, Z, U = C.c_void_p, C.c_size_t, C.c_uint64
class Port:
    def __init__(self, path, app):
        self.l = C.CDLL(path); a = app + "/android/vault/src/main/assets/ocr/"
        self.find, self.read, self.dict = (np.frombuffer(open(a + n, "rb").read(), "u1") for n in ("det.ort", "rec.ort", "en_dict.txt"))
        for n, t in (("network", [P, Z] * 5), ("timed", [P, Z] * 4), ("lines", [P, Z] * 4 + [U, U, P, Z]), ("lines_timed", [P, Z] * 4 + [U, U, P, Z]), ("boxes", [P, Z, U, U, P, Z]),
                     ("letters", [P, Z, U, U, P, Z, P, Z, P, Z]), ("group", [P, Z] * 3)):
            f = getattr(self.l, "vb_ocr_" + n); f.argtypes = t; f.restype = C.c_int64; setattr(self, "_" + n, f)
        self.out = np.zeros(1 << 22, "u1")
    def network(self, model, x, room=1 << 23):
        x = np.ascontiguousarray(x, "f4"); d = np.array(x.shape, "u8"); s = np.zeros(8, "u8"); o = np.zeros(room, "f4")
        n = self._network(*p(model), *p(x), *p(d), *p(o), *p(s))
        return n if n < 0 else o[:n].reshape([int(v) for v in s if v] or [0])
    def timed(self, model, x, n):
        d = np.array(x.shape, "u8"); t = np.zeros(n, "u8"); assert self._timed(*p(model), *p(x), *p(d), *p(t)) == 0; return t / 1e6
    def _text(self, n): return n if n < 0 else self.out[:n].tobytes()
    def lines(self, rgba, w, h, find=None, read=None, letters=None):
        g = lambda a, b: b if a is None else a
        return self._text(self._lines(*p(g(find, self.find)), *p(g(read, self.read)), *p(g(letters, self.dict)), *p(rgba), w, h, *p(self.out)))
    def lines_timed(self, rgba, w, h, n):
        t = np.zeros(n + 1, "u8"); assert self._lines_timed(*p(self.find), *p(self.read), *p(self.dict), *p(rgba), w, h, *p(t)) == 0; return t / 1e6
    def boxes(self, q, w, h):
        o = np.zeros(4 * w * h // 10 + 4, "f4"); n = self._boxes(*p(q), w, h, *p(o)); return n if n < 0 else o[:4 * n]
    def letters(self, q, t, c, known):
        s = np.zeros(1, "f4"); k = np.frombuffer(known + b"\n", "u1"); return self._text(self._letters(*p(q), t, c, *p(k), *p(self.out), *p(s))), s[0]
    def group(self, at, texts):
        k = np.frombuffer(b"".join(t + b"\n" for t in texts) or b"\0"[:0], "u1"); return self._text(self._group(*p(at), *p(k), *p(self.out)))
def p(a): return a.ctypes.data, a.size
