"""The two answers with which a device logs in to a relay, for keys made here and thrown away: a line in, a line out (hex)."""
import json, sys
from blake3 import blake3
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat
from nacl.public import Box, PrivateKey, PublicKey

for line in sys.stdin:
    a = line.split()
    b = bytes.fromhex(a[2])
    if a[0] == "iroh":
        # a[1]: the version that the relay chose, a[3]: its URL. From version 3 on the text is bound to it.
        k = Ed25519PrivateKey.generate()
        h = blake3(derive_key_context=f"iroh-relay handshake v{3 if a[1] == 'iroh-relay-v3' else 1} challenge signature")
        h.update(b)
        if a[1] == "iroh-relay-v3":
            h.update(a[3].encode())
        out = b"\x01" + k.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw) + b"\x40" + k.sign(h.digest())
    else:
        k = PrivateKey.generate()
        body = bytes(k.public_key) + bytes(Box(k, PublicKey(b)).encrypt(json.dumps({"version": 2, "CanAckPings": True}).encode()))
        out = b"\x02" + len(body).to_bytes(4, "big") + body
    print(out.hex(), flush=True)
