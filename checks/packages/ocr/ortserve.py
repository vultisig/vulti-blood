# The real ONNX Runtime for kotlin/Ort.kt: models and inputs in, answers out.
import os, struct, sys
import numpy as np, onnxruntime as ort
i, o, s = sys.stdin.buffer, sys.stdout.buffer, []
n4 = lambda: struct.unpack(">i", i.read(4))[0]
while True:
    k = n4()
    if k == 2: break
    if k == 0:
        opt = ort.SessionOptions(); opt.intra_op_num_threads = int(os.environ.get("ORT_THREADS", "1"))
        s.append(ort.InferenceSession(i.read(n4()), opt, providers=["CPUExecutionProvider"])); o.write(struct.pack(">i", len(s) - 1))
    else:
        d = n4()
        r = n4(); dims = struct.unpack(f">{r}q", i.read(8 * r))
        x = np.frombuffer(i.read(4 * int(np.prod(dims))), "<f4").reshape(dims)
        y = np.ascontiguousarray(s[d].run(None, {"x": x})[0], "<f4")
        o.write(struct.pack(f">i{y.ndim}q", y.ndim, *y.shape)); o.write(y.tobytes())
    o.flush()
