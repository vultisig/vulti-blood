#!/usr/bin/env python3
"""How long one line of 200 KB takes to be shown and to have the cursor put in it, full of marks that find no other half: speed.py [folder of build.sh]. Red over LIMIT seconds."""
import ctypes, os, sys, time
LIMIT = 0.5
d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../target/fuzz")
def lib(n):
    l = ctypes.CDLL(f"{d}/note-{n}.so"); L = getattr(l, f"{n}_looks"); E = getattr(l, f"{n}_edits"); T = getattr(l, f"{n}_title"); P, Z, U = ctypes.c_char_p, ctypes.c_size_t, ctypes.c_uint64
    L.argtypes = [P, Z, P, Z]; E.argtypes = [P, Z, U, U, U, P, Z]; T.argtypes = [P, Z, P, Z]; L.restype = E.restype = T.restype = ctypes.c_int64; return L, E, T
new, old = lib("nb"), lib("na"); out = ctypes.create_string_buffer(1 << 26); bad = 0
def one(f, b, at=None):
    t = time.time(); r = f(b, len(b), out, len(out)) if at is None else f(b, len(b), at, 5, 0, out, len(out)); assert r >= 0; return time.time() - t
for u in ("_a ", "*a ", "[a](b", "**a* ", "__a ", "~~a ", "**a**", "[a](b) ", "`a", "`a` ", "![a](b", "e\u0301\u0301", "\u0301", "https://", "https://a ", "[", "](", "|", "- ", "_a_b_ ", "word ", "| a ", "\ud83d\ude00_".encode("utf-16", "surrogatepass").decode("utf-16")):
    k = lambda n: (u * (n // len(u.encode()) + 1)).encode()[:n]
    big = k(200_000); a, e, n = one(new[0], big), one(new[1], big, 100_000), one(new[2], big); red = max(a, e, n) > LIMIT; bad += red
    print(f"{'RED  ' if red else ''}{u!r:14} shown {a:6.3f} s, edits {e:6.3f} s, title {n:6.3f} s")
sys.exit(bad > 0)
