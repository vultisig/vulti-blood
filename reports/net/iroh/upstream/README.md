# Wishes for upstream, from the iroh port

**Drafts. Nothing is posted.** 2026-12-27. Before any is: run again on the newest release and `dev`, search for duplicates again, and have the coordinating session read it.

## 1. `std.crypto`: one AES block, or a header-protection mask

QUIC header protection (RFC 9001, 5.4.3) needs one AES-ECB block of a 16-byte sample. `std.crypto` has a bitsliced AES inside `aes.blood`, but all of it is private, so a QUIC written in Blood has to copy the file.
`chacha20_block`, which the ChaCha20 form needs, is public already. Wanted: a function for AES-128 and AES-256 that takes a prepared key and one block, with the wiping and constant-time checks AES-GCM has.
Searched 27 December ("header protection"): no such issue.

## 2. `pkg/tls`: raw public keys (RFC 7250)

`client_certificate_type` and `server_certificate_type` with RawPublicKey, both roles. The peer is checked by an expected SubjectPublicKeyInfo, or its key is handed to the caller, in place of a chain and a name.
Used where the key is the identity. Searched 27 December ("raw public key", "7250"): no issue asks for it. Issues 2515 and 5896 ask to pin a certificate, which is another thing.

## 3. `pkg/tls`: the QUIC mode of `bn/pr10-tls`

Issue 1966 asks for handshake messages by level already. `QuicTlsSession` in pull request 3141 answers it and was not merged. Nothing new to file; at most a word on 1966 that a sans-I/O QUIC would use it.
