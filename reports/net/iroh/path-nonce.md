# For a cryptographer: the nonce of a packet on a second path

For reading before any release. Decision 95 allows iroh's direct way, built as the released iroh has it, and wants this part read by a cryptographer before any release. It is **on in Vulti Blood's own test builds
and off in every release build** (`IROH_DIRECT` in `blood/ui_app/core/build_kind.blood` and `in_release/build_kind.blood`), until somebody who can judge it has read this page. A release build that had it on is not made (`vb_unread_off` in
`release/lib.sh`) and not let through (`release/check.py` finds its mark; `release/gate.sh` shows both on a broken copy). With it off `Options.paths` is 0, and no path but 0 begins: tests `with one side alone knowing of several paths there is one`
and `without paths nothing that is said of them is taken`. On path 0 the nonce is the one from before: test `on path 0 the nonce is what it was before there were paths`, 2,000,000 cases.

**Why.** One QUIC connection is to have two paths and more, one by the relay and one directly, so that it moves from one to the other without a new handshake. Each path counts its packets by itself, all have the same key.

**What goes into the nonce.** Each direction has one AEAD key and one IV of 12 bytes from TLS 1.3 (RFC 9001, 5.1 and 5.3). With one path the nonce is the IV XOR the packet number. draft-ietf-quic-multipath-21, section 2.4, and with it iroh 1.7.0
(read: rustls 0.23.48, `crypto/cipher.rs`, `Nonce::for_path`; noq-proto 1.7.0, `crypto/rustls.rs`, gives it the path's number) put the path's number in front. The IV is XORed with this number of 96 bits, big-endian:

    path number (32 bits) || packet number (64 bits, of which QUIC uses 62)

For path 0 that is bit for bit the nonce with one path. In ours: `packet_nonce` in `blood/net/iroh/quic/protect.blood`, five lines; every seal and every opening of a QUIC packet goes through it. The header that is authenticated stays the packet's
own, without the path: the receiver knows the path from the connection ID, which belongs to one.

**Unchanged:** the AEADs, the key schedule, the IV, the header protection, the handshake, all randomness.

## What has to hold, and where it is

| | Condition | Where | What looks at it |
|---|---|---|---|
| 1 | A path number is used once in a connection. It does not come back after the path was given up, after a failed try or a lost message, and one that the other side gave up is refused | `ways.blood`: `highest` only rises; `WayNumbers` holds what is used up; `begin_way` asks both; the peer's IDs for a path are spent with it | tests `a path's number is never open twice`, `numbers that are used up stay so`; the fuzzer's rule 29 |
| 2 | On a path, in a direction, the packet number only rises: a change of keys, an address or an ID does not set it back. The number is taken from the path itself | `next_header`; the number moves with all else of the path in `turn_to` | test `no key, path and number comes twice`: a list of all that was sealed, over loss, paths that come and go and changes of keys; rule 29 |
| 3 | The limits of a key (packets sealed; packets that did not open; RFC 9001, 6.6) count all paths together | `Connection.sealed`, `can_seal` | by reading |
| 4 | Keys change for all paths at once, and not again before the change was acknowledged. Old ones stay three times the longest probe timeout of all paths | `key_update.blood`, `UpdateMarks` for each path, `longest_three_ptos` | the same test; 14 changes, below |
| 5 | The path comes from the connection ID and never from the address | `way_of` | not opened with another path, below |
| 6 | Only packets after the handshake have a path other than 0, and only when both sides offered it. A path above the agreed number is refused before anything is kept for it | `take_way_frame`, `begin_way` | tests; the fuzzer |
| 7 | A packet number of 2^62 or more is refused before there is a nonce | `seal_payload`, `open_payload` | by reading |

## What was compared with the released library

`checks/net/iroh/nonce/run.sh`: the released side is rustls 0.23.48's `encrypt_in_place_for_path` and `decrypt_in_place_for_path`, the call that noq-proto 1.7.0 makes, from the lock file of the released app's library.
Made-up keys, AES-128-GCM (its keys derived from a connection ID on both sides), AES-256-GCM and ChaCha20-Poly1305, 2000 packets each; path numbers 0, 1, 2, 3, 7, 255, 256, 65535, 2^24, 2^31, 2^32-1 and others at random; packet numbers from 0 to 2^62-1; payloads of 1 to 1400 bytes.

| | |
|---|---|
| Sealed by ours, the same bytes as theirs | 6000 of 6000 |
| Sealed by theirs, opened by ours | 6000 of 6000 |
| Sealed by ours on other paths with other numbers, opened by theirs | 6000 of 6000 |
| Not opened by ours with another path (lowest bit, highest bit), number or header | 24,000 of 24,000 |

Copies that are wrong on purpose, all seen (`BROKEN=1`): the path left out; paths 0 and 1 with the same nonce; 16 bits of the path alone; the path XORed into the packet number's half; 32 bits of the number alone. In the engine's tests and the fuzzer,
seen as well: a path's numbers begun again, a number used again, a path taken for path 0 in the header, used-up path numbers forgotten.

Whole connections with the released library itself (`libvulti_net.so`), dialled either way: by the relay first, then directly, two paths open, on one machine and on two rented ones behind a router each; streams, asks, 1 MB each way. With a build
that changes the keys every second: 14 changes in 15 seconds with two paths open, no ask lost and no pause, either side having begun the connection.

**Not done:** nobody who is a cryptographer has read it. A key's limits were never reached in a run. rustls refuses nothing here that ours would have to: its two calls take any path and number.

## Who hears of addresses

Beside the nonce, and for the same reader. A direct way is looked for with the vault's own devices alone. The other side has proved its key by then; the key counts, and not the sender that the relay names. Anybody else, another person's device among them,
hears no address of this one, has nothing sent to an address that it names, and gets no answer where it writes to our socket directly. No question goes to this machine itself or to an address that stands for a relay. In `reach.blood` (`allow_reach`,
`may_be_asked`) and `air.blood` (`may_meet`); tests `who is not allowed to look for a direct way hears no address`, `what may be asked`, and `app.py meets` with whole nodes, the released one too, and a relay that lies about the sender. Broken copies of each are seen.

A device that is being added is in no list yet. For it the app can say so by connection (`kin`), once its own session on that very connection has proved who is there: then that one connection, until it ends or the word is taken back, is treated as one with
a device of the vault. Each side says it for itself, and another connection of the same two gains nothing by it. Whether the session has proved it is for the caller, and not for this library. Test: `app.py kin`; broken copies of each of these rules are seen.

## The questions

1. Is it right to take this over as it stands, under these conditions? The draft is not an RFC yet; the released app has it on.
2. With AES-GCM a nonce that comes twice gives away the authentication key. Conditions 1 and 2 are all that stands before it, by counters in memory that die with the connection. Is there a case that the table leaves out?
3. The limit of packets for a key (2^23 for AES-GCM) is counted over all paths. Is that the right reading of the draft?
