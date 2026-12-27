#!/usr/bin/env python3
"""The file residue_quick.c reads: inputs and patterns (residue_look.h) for the quick store, the memo,
vault slots and passkeys. All of it made up here: nobody's keys. The answers of the device's key are not
those of a key: the library takes any 32 bytes.

  residue_quick.py > file"""
import base64, hashlib, hmac, struct

N = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551


def drawn(c, n): return bytes(((256 * c + j + 1) * 0x9E3779B1 & 0xFFFFFFFF) >> 23 & 255 for j in range(n))
def plain(name, b): print(name, bytes(b).hex())
def both(name, b): plain(name + ",start", b[:16]); plain(name + ",end", b[-16:])
def mac(k, *d): return hmac.new(k, b"".join(d), "sha256").digest()
# The allocator writes over the first 16 bytes of a freed block: `tail` lies wholly after them.
def pair(name, b): plain(name, b[8:24]); plain(name + ",tail", b[-16:])
def key(z, info): return mac(mac(bytes(32), z), info, b"\1")


def scalar(name, v):
    for how, b in (("big", v.to_bytes(32, "big")), ("little", v.to_bytes(32, "little")), ("montgomery", (v * 2 ** 256 % N).to_bytes(32, "little"))): pair(f"{name},{how}", b)


def hchacha(k, n):
    s = list(struct.unpack("<16I", b"expand 32-byte k" + k + n))
    def q(a, b, c, d):
        for x, y, z, r in ((a, b, d, 16), (c, d, b, 12), (a, b, d, 8), (c, d, b, 7)):
            s[x] = s[x] + s[y] & 0xFFFFFFFF; v = s[z] ^ s[x]; s[z] = (v << r | v >> 32 - r) & 0xFFFFFFFF
    for _ in range(10):
        for i in range(4): q(i, 4 + i, 8 + i, 12 + i)
        for i in range(4): q(i, 4 + (i + 1) % 4, 8 + (i + 2) % 4, 12 + (i + 3) % 4)
    return struct.pack("<8I", *s[:4], *s[12:])


u32 = lambda n: struct.pack("<I", n)
u64 = lambda n: struct.pack("<Q", n)
def b(x): x = x.encode() if isinstance(x, str) else x; return u32(len(x)) + x
def totp(secret): return b(secret) + b("") + b("") + b"\6" + u32(30) + b"\0\6\0\0"
def passkey(rp, k): return b(rp) + b(b"id-of-it") + b(b"h") + b("ann") + b("") + b(k) + u64(1)


def entry(i, host, password="", notes="", code=None, pk=None, item=None):
    e = b(i) + b(host) + b("ann") * (item is None) + b("") * (item is not None) + b(password) + b(notes) + (b"\0" if item else b"\1") + u64(1) + u64(1) + b"\0" + b"\0"
    e += (b"\1" + totp(code) if code else b"\0") + (b"\1" + pk if pk else b"\0") + b"\0" + u32(0)
    e += b"\1" + b(item[0]) + b(item[1]) + u32(len(item[2])) + b"".join(b(k) + b(v) for k, v in item[2]) + b("") if item else b"\0"
    return e + b"\0\0" + u64(0) + b"\0\0" + u32(0) + b("") + b("") + u32(0) + b"\0"


z = [hashlib.sha256(b"an answer %d" % i).digest() for i in range(4)]
password, newer, notes = "a password that no one has, made up", "another password, that one put in later", "where the spare key lies: under the third stone"
code = base64.b32encode(hashlib.sha512(b"a code").digest()[:35]).decode()
number, state = "4111 2222 3333 4444 5555 6666 7777", b"the state of a vault: " + hashlib.sha256(b"state").hexdigest().encode() * 3
pk = hashlib.sha256(b"a passkey").digest()
note, wifi = ("note", "Taxes", []), ("card", "Visa", [("number", number)])
entries = [entry("e1", "bank.com", password, notes, code), entry("e2", "example.com", pk=passkey("example.com", pk)), entry("e3", "", item=note, notes=notes), entry("e4", "", item=wifi)]
names = ["bank", "example"]            # then the names that are no site's: card, note, taxes, visa
plain("entries", u32(4) + b"".join(entries))
plain("credential", b("ann") + b(newer) + b"\1" + totp(code) + b(notes) + b"\0\0" + b(""))
plain("passkey", passkey("example.com", pk))
answers = [z[i % 4] if i < 4 else hashlib.sha256(b"an answer %d" % i).digest() for i in range(6)]
for n in (1, 2, 6): plain(f"answers{n}", u32(n) + b"".join(b(x) for x in (answers[:n] if n != 2 else [z[0]] * 2)) + b"\0")
plain("refused0", u32(0) + b"\1" + b("Cancelled")); plain("refused1", u32(1) + b(z[0]) + b"\1" + b("Cancelled")); plain("refused3", u32(3) + b"".join(b(x) for x in answers[:3]) + b"\1" + b("Cancelled"))
plain("wrong1", u32(1) + b(answers[5]) + b"\0")
plain("exampleanswer", u32(1) + b(answers[1]) + b"\0")
plain("state", state)

both("password", password.encode()); both("newer", newer.encode()); both("notes", notes.encode()); both("state", state); both("card,number", number.encode())
# Texts of 23 bytes or fewer lie in the value itself, not in a block of their own: what is moved about leaves them.
short = ["one short passwd 1", "two short passwd 2", "3 short passwd new", "9111 2222 3333 4444"]
plain("shortentries", u32(3) + entry("e1", "bank.com", short[0]) + entry("e2", "bank.com", short[1]).replace(b("ann"), b("bob"), 1) + entry("e4", "", item=("card", "Visa", [("number", short[3])])))
plain("shortlogin", b("eve") + b(short[2]) + b"\0" + b("") + b"\0\0" + b(""))
for i, x in enumerate(short): plain(("short,first", "short,second", "short,new", "short,card")[i], x.encode()[:16])
pair("code,text", code.encode()); pair("code,bytes", base64.b32decode(code)); both("code,hex", base64.b32decode(code).hex().encode())
both("passkey", pk); pair("passkey,hex", pk.hex().encode()); scalar("passkey.d", int.from_bytes(pk, "big") % N)
for i, x in enumerate(answers):
    both(f"z{i}", x); both(f"z{i}.prk", mac(bytes(32), x)); both(f"z{i}.name", key(x, b"vulti/quick/key/v1"))
both("z0.host", key(z[0], b"vulti/quick/host-key/v2:bank.com")); both("z1.host", key(z[1], b"vulti/quick/host-key/v2:example.com"))
# The names a memo keeps with their points lie one after another, as nowhere else, in the order a rebuild asks for them.
for how, order in (("first", ["bank", "example", "card", "note", "taxes", "visa"]), ("sorted", ["bank", "card", "example", "note", "taxes", "visa"])):
    both(f"memo.names,{how}", "".join("name:" + n for n in order).encode())
slot = key(z[0], b"vulti/vault-slot/key/v1")
both("slot", slot); both("slot.sub", hchacha(slot, drawn(100, 16)))
# What stands for the answers that are not there yet, and the keys of it: the first draw. Also a new passkey's key.
other = drawn(0, 32)
both("drawn", other); both("drawn.prk", mac(bytes(32), other)); both("drawn.name", key(other, b"vulti/quick/key/v1")); both("drawn.host", key(other, b"vulti/quick/host-key/v2:bank.com"))
scalar("drawn.d", int.from_bytes(other, "big") % N)
# The nonce of the signature that passkey_assert makes: RFC 6979.
msg = hashlib.sha256(hashlib.sha256(b"example.com").digest() + b"\x1d" + bytes(4) + bytes([7]) * 32).digest()
V, K = b"\1" * 32, bytes(32)
h = (int.from_bytes(msg, "big") % N).to_bytes(32, "big")
for t in (b"\0", b"\1"): K = mac(K, V, t, pk, h); V = mac(K, V)
V = mac(K, V); scalar("sign.k", int.from_bytes(V, "big"))
# The vault whose session seals the memo (residue_opening.py): its m, and the key a memo is sealed under.
m = drawn(20, 32)
prk = mac(bytes(32), m); author = mac(prk, b"vulti/author-key/v3", b"\1")
both("memo.key", hashlib.sha256(b"vulti/local/v1/quick-key-memo" + author).digest())
