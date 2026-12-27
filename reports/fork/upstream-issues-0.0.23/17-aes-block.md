Title: [std] A public AES block encryption, for QUIC header protection
Labels: enhancement

**Problem**
QUIC protects its packet headers with one AES block: `mask = AES-ECB(hp_key, sample)` (RFC 9001, 5.4.3). `std.crypto` has what is needed, constant-time bit planes and the AES instructions, but only `AesGcmKey` is public, and a single block cannot be had from GCM. A QUIC library in Blood has to write AES a second time. Read on 0.0.25 (427981f4) and dev (08cf1146).

**Proposed behavior**
```blood
let k = std.crypto.AesBlockKey.new(key)?      // 16 or 32 bytes, else AeadError.InvalidKeyLength
let mask = k.encrypt(sample)                  // [u8; 16] -> [u8; 16]
k.wipe()
```
It needs no new AES: the first block of the hardware counter stream that begins at `sample`, over zeros, is `E_K(sample)`; without AES instructions `aes_encrypt` on the planes gives it.

**Alternatives**
- `pub` on the internals. That would show the plane layout, which callers should not depend on.
- A function for the QUIC mask alone. Other protocols (AES-CMAC, AES-SIV, key wrap) want the block too.

I have this on a fork, about 40 lines with tests from FIPS 197, SP 800-38A and RFC 9001 A.2. Decryption is not needed for it and not proposed.
