#!/usr/bin/env python3
"""The files residue_ssh.c reads, from the case program's output.

  vb-mac-cases 1 1 ssh | residue_ssh.py <folder>

The shares are the first two whole ones of one vault, made for the test. What the
library will draw is known (`drawn`, as residue_ssh.c gives it), so the nonces and
the sealing are worked out here, apart from both implementations."""
import hashlib, json, struct, sys
from pathlib import Path
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

L = 2**252 + 27742317777372353535851937790883648493
KEY_ID = b"residue's key id"
drawn = lambda which, n: bytes((which * 89 + 7 * i * i + 29 * i + 5) % 251 for i in range(n))
sha512 = lambda *p: hashlib.sha512(b"".join(p)).digest()
framed = lambda b: len(b).to_bytes(4, "big") + b

d, p, out, blobs = sys.stdin.buffer.read(), 0, Path(sys.argv[1]), {}
while len(blobs) < 2:
    n = struct.unpack_from("<I", d, p)[0]; r = d[p + 4:p + 4 + n]; p += 4 + n
    if r[1:1 + r[0]] != b"key_share_from_bytes": continue
    blob = r[1 + r[0] + 5:][:struct.unpack_from("<I", r, 2 + r[0])[0]]
    try: share = json.loads(blob)["v3"]; share["sign"]["secret"]
    except (ValueError, KeyError, TypeError): continue
    blobs[share["id"]] = blob
one, two = (json.loads(blobs[i])["v3"]["sign"] for i in (1, 2))
assert one["public"] == two["public"]

group = bytes.fromhex(one["public"]["group_public"])
t = int.from_bytes(sha512(framed(b"vulti/ssh-key/v1"), framed(group), framed(KEY_ID)), "little") % L
root = int.from_bytes(bytes(one["secret"]), "little")
moved = (root + t) % L
nonce = lambda which, half: int.from_bytes(sha512(b"FROST-ED25519-SHA512-v1", b"nonce", drawn(which, 64)[32 * half:32 * half + 32], moved.to_bytes(32, "little")), "little") % L

scalars = {"root": root, "key share": moved, **{f"nonces of {w}": nonce(w, 0) for w in (1, 2, 3, 4)}, **{f"2nd nonce of {w}": nonce(w, 1) for w in (1, 2, 3, 4)}}
lines = []
# The middle, and the last 16 bytes: the allocator writes over the first 16 of a freed block.
pair = lambda name, b: [(name, b[8:24]), (name + ",tail", b[-16:])]
for name, v in scalars.items():
    name = name.replace(" ", "_")
    lines += [*pair(f"{name},little", v.to_bytes(32, "little")), *pair(f"{name},big", v.to_bytes(32, "big")),
              *pair(f"{name},montgomery", (v * 2**256 % L).to_bytes(32, "little")), (f"{name},hex", v.to_bytes(32, "little").hex()[16:32].encode())]
lines.append(("root,json", ",".join(map(str, one["secret"][8:20]))[:16].encode()))
for w in (1, 2, 3, 4): lines += [*pair(f"drawn_for_{w}", drawn(w, 64)[:32]), (f"drawn_for_{w}(b)", drawn(w, 64)[40:56])]

# The device's key is made up; what is sealed to it is sealed with draw 9.
own = ec.derive_private_key(int.from_bytes(b"made up device key, not a secret", "big"), ec.SECP256R1())
e = ec.derive_private_key(int.from_bytes(drawn(9, 32), "big"), ec.SECP256R1())
x = own.exchange(ec.ECDH(), e.public_key())
lines += pair("shared", x) + pair("shared,limbs", x[::-1])
(out / "patterns").write_text("".join(f"{n} {b.hex()}\n" for n, b in lines))
(out / "one.json").write_bytes(blobs[1]); (out / "two.json").write_bytes(blobs[2]); (out / "shared").write_bytes(x)
(out / "own").write_bytes(own.public_key().public_bytes(Encoding.X962, PublicFormat.UncompressedPoint))
print(f"{len(lines)} patterns")
