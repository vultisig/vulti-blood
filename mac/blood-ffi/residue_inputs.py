#!/usr/bin/env python3
"""The file residue_emergency.c or residue_cosign.c reads, from the case
program's output. Shares, parts and keys were made for the test.

  vb-mac-cases 1 1 <group> | residue_inputs.py <group> <file>

Lines "<name> <hex>": inputs, and patterns (a comma in the name), 16 bytes of
one form of a secret. A scalar's forms: hex, big, little, Montgomery's.

The allocator writes over the first 16 bytes of a block that is freed, so of each
form one pattern lies wholly after them (`tail`: the last 16 bytes)."""
import hashlib, hmac, json, struct, sys

P384 = (48, 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973, "big")
P256 = (32, 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551, "big")
ED = (32, 2**252 + 27742317777372353535851937790883648493, "little")
group, lines = sys.argv[1], []


def plain(name, b): lines.append((name, bytes(b)))
def both(name, b): plain(name, b[8:24]); plain(name + ",tail", b[-16:])
def raw_of(v): return bytes.fromhex(v) if isinstance(v, str) else bytes(v)


def scalar(name, value, kind):
    size, order, ends = kind
    raw = raw_of(value)
    v = int.from_bytes(raw, ends)
    assert len(raw) == size and 0 < v < order, name
    plain(name + ",hex", (value if isinstance(value, str) else raw.hex()).encode()[-24:-8])
    both(name + ",big", v.to_bytes(size, "big"))
    both(name + ",little", v.to_bytes(size, "little"))
    both(name + ",montgomery", (v * 2 ** (8 * size) % order).to_bytes(size, "little"))


def share(name, blob):
    s = json.loads(blob)["v3"]
    scalar(name + ".x", s["secret"], P384); scalar(name + ".k", s["pq"], P256)
    if s.get("sign"): scalar(name + ".root", s["sign"]["secret"], ED)


def drawn(c, n): return bytes(((256 * c + j + 1) * 0x9E3779B1 & 0xFFFFFFFF) >> 23 & 255 for j in range(n))


def cases():
    d, p = sys.stdin.buffer.read(), 0
    while True:
        n = struct.unpack_from("<I", d, p)[0]
        if not n: return
        r = d[p + 4:p + 4 + n]; p += 4 + n
        name, q, a = r[1:1 + r[0]].decode(), 2 + r[0], []
        for _ in range(r[q - 1]):
            m = struct.unpack_from("<I", r, q)[0]; a.append(r[q + 4:q + 4 + m]); q += 4 + m
        x = struct.unpack_from(f"<{r[q]}Q", r, q + 1); q += 1 + 8 * r[q]
        q += 4 + struct.unpack_from("<I", r, q)[0]
        yield name, a, x, struct.unpack_from("<i", r, q)[0], r[q + 4:]


held = {}
def follow(name, a, x, n, out):
    """Which share is in which place."""
    if n == 9 and out[0] == 0 and struct.unpack_from("<Q", out, 1)[0] >> 8 == 0x0B1EC70B1EC70B: held[out[1]] = a[0] if name == "key_share_from_bytes" else None


if group == "emergency":
    for name, a, x, n, out in cases():
        follow(name, a, x, n, out)
        s = {i: json.loads(held[i])["v3"] for i in range(3) if held.get(i)}
        if len(s) == 3 and [s[i]["id"] for i in range(3)] == [1, 4, 5] and all(t.get("sign") and t.get("pq") for t in s.values()): break
    plain("one", held[0]); plain("four", held[1])
    share("four", held[1])
    passphrase, key = b"nine lives of a grey cat, and a tail", hashlib.sha256(b"a picture key").digest()[:16]
    plain("passphrase", passphrase); plain("passphrase,start", passphrase[:16]); plain("passphrase,middle", passphrase[14:30]); plain("passphrase,tail", passphrase[-16:])
    plain("key", key); plain("picture,key", key)
    # As a picture carries it: a byte for each bit.
    plain("picture,bits", [key[4 + i // 8] >> 7 - i % 8 & 1 for i in range(16)])
    # What it opens with: HKDF's, and the passphrase stretched over the salt the C program draws.
    prk = hmac.new(bytes(32), key, "sha256").digest()
    aead = hmac.new(prk, b"vulti/emergency/key/v2\x01", "sha256").digest(); plain("picture,aead", aead[:16]); plain("picture,aead,tail", aead[16:]); plain("picture,prk,tail", prk[16:])
    stretched = hashlib.pbkdf2_hmac("sha256", passphrase, drawn(0, 16), 1 << 20)
    plain("stretched,start", stretched[:16]); plain("stretched,end", stretched[16:])
    plain("new,key", drawn(5, 16))
else:
    parts, enrolled, opened = {}, None, None
    allowed = None
    for name, a, x, n, out in cases():
        follow(name, a, x, n, out)
        ok = n > 0 and out[0] == 0
        if name == "enroll_part" and ok and x[0] & 255 < 3: parts[out[5:]] = (held[x[0] & 255], a[0], x[1], a[1])
        if name == "enroll_cosigner" and ok and not enrolled:
            m = struct.unpack_from("<I", a[1], 4)[0]; one, two = a[1][8:8 + m], a[1][12 + m:]
            enrolled = (one, two, a[0], out[1])
        if enrolled and len(enrolled) == 4 and name == "key_share_to_bytes" and x[0] & 255 == enrolled[3]: enrolled = enrolled[:3] + (out[5:], 0)
        if name == "cosign_unlock" and ok and not allowed:
            m = struct.unpack_from("<I", a[1], 4)[0]; allowed = (a[1][8:8 + m], a[1][12 + m:])
        if name == "seal_enroll_part" and ok and not opened: opened = [a[0], a[1], out[5:]]
        if name == "open_enroll_part_finish" and ok and opened and a[1] == opened[2] and len(opened) == 3: opened.append(a[2])
        if enrolled and opened and len(opened) == 4: break
    one, two, public, c, _ = enrolled
    of_a, pair, cid, seed = parts[one]
    for n, b in [("a", of_a), ("b", parts[two][0]), ("part_a", one), ("part_b", two), ("public", public), ("pair", pair), ("seed", seed), ("id", [cid]),
                 ("challenge", allowed[0]), ("other", allowed[1]), ("sealed_part", opened[0]), ("own", opened[1]), ("sealed", opened[2]), ("shared", opened[3])]: plain(n, b)
    share("a", of_a); share("c", c)
    for n, t in [("part_a", one), ("part_b", two), ("sealed_part", opened[0])]:
        j = json.loads(t); scalar(n + ".x", j["x"], P384); scalar(n + ".k", j["k"], P256)
    plain("seed,start", seed[:16]); plain("seed,end", seed[16:])
    both("shared,big", opened[3]); both("shared,little", opened[3][::-1])
    plain("new,seed", drawn(5, 16))
    # The nonce of a partial and of a proof: the first draw.
    scalar("nonce", drawn(0, 48), P384)
with open(sys.argv[2], "w") as f: f.writelines(f"{n} {b.hex()}\n" for n, b in lines)
print(f"{sum(',' in n for n, _ in lines)} patterns")
