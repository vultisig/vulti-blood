# For a cryptographer: the nonce of a packet on a second path

A question, not a change: nothing of it is written. Our QUIC has one path. Direct connections would need several in one connection.

**Now.** Each direction has one AEAD key and one IV of 12 bytes from TLS 1.3 (RFC 9001, 5.1 and 5.3). The nonce is the IV XOR the packet number, as a big-endian number of 96 bits. A packet number is used once for a key, so a nonce is.

**What draft-ietf-quic-multipath-21 does**, and with it iroh 1.7.0 (READ: rustls 0.23.48, `crypto/cipher.rs`, `Nonce::for_path`; noq-proto 1.7.0 calls it with the path's number). Each path counts its packets from 0, all paths have the same key and IV. The nonce is the IV XOR this number of 96 bits, big-endian:

    path number (32 bits) || packet number (64 bits, of which QUIC uses 62)

- For path 0 that is bit for bit today's nonce. Path 0 is the one that every connection begins with, and the only one we have.
- The additional data stays the packet's header, and the header protection stays as it is. The path's number is not in the header: the receiver has it from the connection ID, which belongs to one path. A wrong path gives a wrong nonce, and the packet does not open.

**What has to hold** (sharpened by the review of the secrets session):

1. A path number is given out once in a connection, by a counter that only goes up. It does not come back after the path was given up, a failed validation or a lost message, and one that the other side gave up is refused. At the end of the range the connection closes.
2. On each path and in each direction the packet number only goes up. Neither a change of keys nor another address or connection ID resets it. Sealing takes the number from the path itself, and nobody hands one in. Once a path's state is gone, nothing can seal on it.
3. The limits of a key (packets sealed, and packets that did not open, RFC 9001, 6.6) count all paths together.
4. A change of keys is for all paths at once, and there is no second before the first is acknowledged. Old keys stay for three times the longest probe timeout of all paths, 60 seconds at most, as in noq-proto (READ, `set_key_discard_timer`, `max_pto_for_space`).
5. The path comes from the connection ID, never from the address a packet came from. An ID belongs to one path for good, and there are no empty IDs (READ there too).
6. Only packets after the handshake have a path other than 0, and only when both sides offered it in the handshake. A path above the agreed number is refused before anything is kept for it.
7. A packet number of 2^62 or more is refused before a nonce is made.

**Unchanged:** the AEADs, the key schedule, the IV, the header protection, the handshake, all randomness.

**Tests that would come with it:** the vectors in rustls (`crypto/ring/quic.rs`, the multipath tests, one of them after picoquic's); path 0 bit for bit as before; one number on two paths gives two nonces, and a packet of one path does not open on another; a record, in tests alone, of every key, path and number sealed, with no repeat over given-up paths, changes of keys and loss, and a broken copy that uses a path's number again has to turn it red; both directions with the real noq-proto, a change of keys with two paths open among them.

**The question:** is it right to take this over as it stands, under these conditions?
