#!/usr/bin/env python3.12
"""This app's TPM keys beside the released app's own TpmKeys, on one TPM 2.0 in software (swtpm).     tpm.py PROBE RELEASED
PROBE: tpm_probe.blood, built in a workspace of the Linux app. RELEASED: opt/vulti of the released package, unpacked: its jar is asked, through tpm2-tss.
Needs swtpm, libtss2-esys, libtss2-tctildr, libtss2-mu, libtss2-tcti-device, a JDK, python3-cryptography, root (for /dev/tpmrm0, which must not be there). Made-up keys alone."""
import hashlib, os, shutil, struct, subprocess as sp, sys, tempfile
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from tpm_soft import Tpm
probe, lib = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]) + "/lib/app/*"; here = os.path.dirname(os.path.abspath(__file__)); bad = 0
T = tempfile.mkdtemp(prefix="vtpmc"); J = T + "/j"; C, H = ec.SECP256R1(), hashes.SHA256()
sp.run(["javac", "-cp", lib, "-d", J, here + "/TpmReleased.java"], check=True, stderr=sp.DEVNULL)
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def ours(d, *a): return sp.run([probe, d, *a], capture_output=True, text=True, timeout=120).stdout.split("\n")[:-1]
def theirs(d, *a): return sp.run(["java", "-cp", J + ":" + lib, "TpmReleased", d, *a], capture_output=True, text=True, timeout=120).stdout.split("\n")[:-1]
def folder(n): os.makedirs(f"{T}/{n}", exist_ok=True); return f"{T}/{n}"
def key(): k = ec.generate_private_key(C); return k, k.public_key().public_bytes(Encoding.X962, PublicFormat.UncompressedPoint)
def pub(h): return ec.EllipticCurvePublicKey.from_encoded_point(C, bytes.fromhex(h))
def code(q): return struct.unpack(">I", q[6:10])[0]
def signed(h, der, m):
    try: pub(h).verify(bytes.fromhex(der), m, ec.ECDSA(H)); return True
    except Exception: return False
NAMES = {0x131: "CreatePrimary", 0x153: "Create", 0x157: "Load", 0x154: "ECDH_ZGen", 0x15D: "Sign"}
def commands(t): return [q for q, a in t.log if code(q) in NAMES]
state, A, B, M = T + "/state", folder("released"), folder("blood"), b"a word to sign"
k, peer = key()

# Both make their keys on the one TPM.
with Tpm(state) as t: ra = theirs(A, "pub"); made_a = commands(t)
with Tpm(state) as t: rb = ours(B, "pub"); made_b = commands(t); extra = [hex(code(q)) for q, a in t.log if code(q) not in NAMES]
ok("the three commands that make keys are the released app's, to the byte", len(made_b) == 3 and made_b == made_a[:3] and [NAMES[code(q)] for q in made_b] == ["CreatePrimary", "Create", "Create"], (made_a, made_b))
ok("nothing else is asked of the TPM", not extra, extra)
ok("what is kept has the released app's form: lengths, attributes and all, but for the key's own numbers", all(
    len(x) == len(y) and x[:4 + 2 + 2 + 2 + 4 + 2 + 2 + 2] == y[:20] for x, y in ((open(f"{A}/{n}", "rb").read(), open(f"{B}/{n}", "rb").read()) for n in ("tpm.device.v1", "tpm.identity.v1"))))

# Each uses the other's keys, and its own.
for who, d, r in (("released", A, ra), ("blood", B, rb)):
    q, own = r[0].split(); want = k.exchange(ec.ECDH(), pub(q)).hex(); ask = ("pub", "zgen", peer.hex(), "sign", M.hex())
    with Tpm(state) as t: x = theirs(d, *ask); used_a = commands(t)
    with Tpm(state) as t: y = ours(d, *ask); used_b = commands(t)
    ok(f"keys made by {who}: both read the same points", x[0] == y[0] == r[0], (x, y))
    ok(f"keys made by {who}: both agree on what software makes of it", x[1] == y[1] == want, (x[1], y[1], want))
    ok(f"keys made by {who}: each one's signature holds", signed(own, x[2], M) and signed(own, y[2], M) and x[2] != y[2])
    # The released app tests its keys at each start, with numbers of its own: those uses are left out.
    keep = [c for c in used_a if not (code(c) == 0x154 and peer[1:33] not in c) and not (code(c) == 0x15D and hashlib.sha256(M).digest() not in c)]
    at = lambda c: c[:10] + (b"" if code(c) in (0x154, 0x15D) else c[10:14]) + c[14:]   # the number that the TPM gave a loaded key
    ok(f"keys made by {who}: every command is the released app's, to the byte", len(used_b) == 5 and sorted(at(c) for c in used_b) == sorted(at(c) for c in keep), (used_b, keep))

# Numbers with zeros in front, which are of 1 in 256 and 1 in 65,536; and points that are none.
q = ra[0].split()[0]; dev = pub(q); short = []; want = []
for zeros, n in ((1, 6), (2, 1)):
    while n:
        k2, p2 = key(); x = k2.exchange(ec.ECDH(), dev)
        if x[:zeros] == bytes(zeros): short.append(p2.hex()); want.append(x.hex()); n -= 1
more = [key() for _ in range(40)]; short += [p.hex() for _, p in more]; want += [s.exchange(ec.ECDH(), dev).hex() for s, _ in more]
with Tpm(state): got = ours(A, *[w for p in short for w in ("zgen", p)])
ok(f"{len(want)} agreements, 7 of them with zeros in front, are software's", got == want, [g for g, w in zip(got, want) if g != w])
off = bytearray(peer); off[64] ^= 1
with Tpm(state): got = ours(A, "zgen", bytes(off).hex(), "zgen", peer[:64].hex(), "zgen", peer.hex())
ok("a point that is not on the curve is refused, and so is a short one; the next is served", got[0].startswith("Fault.Refused") and got[1] == "Fault.Broken" and got[2] == k.exchange(ec.ECDH(), dev).hex(), got)
with Tpm(state): got = ours(A, *[w for i in range(40) for w in ("sign", bytes([i]).hex())])
ok("40 signatures are DER and hold", len(got) == 40 and all(signed(ra[0].split()[1], g, bytes([i])) for i, g in enumerate(got)), got)

# A TPM that is not well.
class Once:
    def __init__(s, n, a): s.n, s.a = n, a
    def __call__(s, q, a):
        if code(q) == 0x154 and s.n: s.n -= 1; return s.a(a)
        return a
ask = ("zgen", peer.hex()); right = [k.exchange(ec.ECDH(), dev).hex()]
said = lambda rc: lambda a: struct.pack(">HII", 0x8001, 10, rc)
def bare(a):
    """The same answer from a TPM that leaves zeros in front away: this one fills them in."""
    n, x, rest = struct.unpack(">H", a[16:18])[0], a[18:50].lstrip(b"\0"), a[50:-5]
    p = struct.pack(">H", len(x)) + x + rest; p = struct.pack(">H", len(p)) + p; assert n == 32
    return a[:2] + struct.pack(">I", 10 + 4 + len(p) + 5) + a[6:10] + struct.pack(">I", len(p)) + p + a[-5:]
with Tpm(state, Once(9, bare)): ok("a number that comes without its zeros gets them back", ours(A, *[w for p in short[:7] for w in ("zgen", p)]) == want[:7])
with Tpm(state, Once(3, said(0x922))): ok("one that is busy is asked again", ours(A, *ask) == right)
with Tpm(state, Once(9, said(0x922))): ok("one that stays busy is given up", ours(A, *ask) == ["Fault.Gone"])
with Tpm(state, Once(1, said(0x101))): ok("a fault of its own is told", ours(A, *ask) == ["Fault.Refused { code: 257 }"])
for at_ in (10, 14, 16):
    with Tpm(state, Once(1, lambda a: a[:at_] + b"\xff\xff" + a[at_ + 2:])): got = ours(A, *ask); ok(f"a length beyond the answer, at {at_}, is no answer", got == ["Fault.Broken"], got)
with Tpm(T + "/another"): got = ours(A, "pub", *ask); ok("another TPM does not take the keys", got and got[-1].startswith("Fault.Refused"), got)
ok("no TPM: said so", ours(A, "pub") == ["Fault.Gone"])
shutil.rmtree(T); sys.exit(1 if bad else 0)
