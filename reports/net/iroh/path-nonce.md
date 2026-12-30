# For a cryptographer: the nonce of a packet on a second path

A question, not a change: nothing of it is written. Our QUIC has one path. Direct connections would need several in one connection.

**Now.** Each direction has one AEAD key and one IV of 12 bytes from TLS 1.3 (RFC 9001, 5.1 and 5.3). The nonce is the IV XOR the packet number, as a big-endian number of 96 bits. A packet number is used once for a key, so a nonce is.

**What draft-ietf-quic-multipath-21 does**, and with it iroh 1.7.0 (READ: rustls 0.23.48, `crypto/cipher.rs`, `Nonce::for_path`; noq-proto 1.7.0 calls it with the path's number). Each path counts its packets from 0, all paths have the same key and IV. The nonce is the IV XOR this number of 96 bits, big-endian:

    path number (32 bits) || packet number (64 bits, of which QUIC uses 62)

- For path 0 that is bit for bit today's nonce. Path 0 is the one that every connection begins with, and the only one we have.
- The additional data stays the packet's header, and the header protection stays as it is. The path's number is not in the header: the receiver has it from the connection ID, which belongs to one path. A wrong path gives a wrong nonce, and the packet does not open.

**What has to hold:**

1. A path number is never used a second time in a connection, not even after its path was given up, and a path's packet numbers never start again.
2. The limits of a key (packets sealed, and packets that did not open, RFC 9001, 6.6) count all paths together. A change of keys is for all paths at once.

**Unchanged:** the AEADs, the key schedule, the IV, the header protection, the handshake, all randomness.

**Tests that would come with it:** the vectors in rustls (`crypto/ring/quic.rs`, the multipath tests, one of them after picoquic's), a run against the real iroh, and a check that no pair of path and packet number is sealed twice.

**The question:** is it right to take this over as it stands, under these two conditions?
