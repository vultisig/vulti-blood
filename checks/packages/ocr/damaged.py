# damaged.py APP LIB SEED COUNT: model files with bytes changed, cut short or
# swapped. The port must refuse them or answer, never trap or read past them.
import sys
import numpy as np
from ctypes import c_char_p as _S
from port import Port
import onnxruntime.tools.ort_format_model.ort_flatbuffers_py.fbs as _
from onnxruntime.tools.ort_format_model.ort_flatbuffers_py.fbs import InferenceSession as IS
q = Port(sys.argv[2], sys.argv[1]); g = np.random.default_rng(int(sys.argv[3])); refused = answered = traps = 0
for model, x in ((q.find, np.zeros((1, 3, 32, 32), "f4")), (q.read, np.zeros((1, 3, 48, 16), "f4"))):
    # Where the file is not weights: names, offsets, shapes, attributes.
    gr = IS.InferenceSession.GetRootAsInferenceSession(bytes(model), 0).Model().Graph(); body = np.ones(model.size, bool)
    for i in range(gr.InitializersLength()):
        t = gr.Initializers(i)
        if t.RawDataLength() > 64:
            a = t._tab.Vector(t._tab.Offset(12)); body[a:a + t.RawDataLength()] = False
    at = np.flatnonzero(body)
    for n in range(int(sys.argv[4])):
        m = model.copy(); k = int(g.integers(6))
        if k == 0: m = m[:int(g.integers(m.size))].copy()
        elif k == 1: a, b = g.choice(at, 2); m[a:a + 4], m[b:b + 4] = m[b:b + 4].copy(), m[a:a + 4].copy()
        elif k == 2: a = int(g.choice(at)) & ~3; m[a:a + 4] = np.array([g.choice([0, 1, 2, 7, 0x7fffffff, 0x80000000, 0xffffffff, m.size])], "<u4").view("u1")
        else: 
            for a in g.choice(at, int(g.integers(1, 4))): m[a] = g.integers(256)
        r = q.network(m, x, 1 << 20); c = q.l.blood_last_trap_code()
        if c: traps += 1; print("TRAP", c, q.l.blood_last_trap_msg() if q.l.blood_last_trap_msg.__setattr__("restype", _S) else q.l.blood_last_trap_msg(), "kind", k, "case", n)
        elif isinstance(r, int): refused += 1
        elif r.size == 0: traps += 1; print('an EMPTY answer, kind', k, 'case', n)
        else: answered += 1
print(f"seed {sys.argv[3]}: refused {refused}, answered {answered}, traps or empty answers {traps}"); sys.exit(bool(traps))
