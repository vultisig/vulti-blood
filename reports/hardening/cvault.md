# Hardening: the vault's cryptographic modules

Branch `harden-cvault` in `/Users/dev/Dev/Vulti/worktrees/harden-cvault`, from 336499a: nine local commits,
nothing pushed. Files: `vault.rs`, `emergency.rs`, `unlock.rs`, `seal3.rs`, `vault3.rs`, and three new test
files. `seal.rs` and `rng.rs` are as they were. No primitive, format, label, nonce or parameter changed.

**The most serious finding: locking the vault did not wipe the logins.** `AUDIT.md` B9 says that the key is
wiped when the session is dropped, and it is. But the session also keeps every entry it has opened, and
freed those as they were: passwords, notes, codes, cards and earlier passwords of the whole vault stayed
readable in freed memory after a lock. Two entries left 24 such blocks. Fixed.

It takes someone who can read the process's memory (a core dump, swap, a debugger) to use this or any of the
wipes below. Nothing was found that a stolen vault file, a paired device or a crafted code alone can use to
get a secret.

## Fixed

Each fix has a test that failed on the code before it. "Blocks" are freed heap blocks that still held a secret.

| Commit | What | Before | After |
|---|---|---|---|
| `71d81cbd0faf9e11edb7bd2497d23240f2f37489` | `{:?}` of `Entry`, `Credential`, `PastPassword`, `PartialUnlock` and `DleqProof` printed the secrets | printed | id, times and epoch only |
| `429319e67c8059b09a4e052d0736b06114ba26c2` | The session's entries at a lock, and when a record is retired | 24 blocks, two entries | 0 |
| `dafd4472f6f7dd23b8c186dce0ba21b9a686d662` | Opening a record: the body, and serde_json's own buffer | 6 | 0 |
| `02aa222a1c78f4db0ffdcc3ba66cc73c2a545ac7` | Saving a record: JSON in a growing buffer, working copies | 6 | 0 |
| `d4b66fb1cc6e9cf6434e041c358412f1247ccb6f` | A quick store's pieces: the card's CVV and PIN, the whole code | 1 | 0 |
| `64fb6d2ef94caf0e8441d236337c1a24463ed3cd` | The password history, when a password changes | 7 | 0 |
| `6818e3ae2158f21f367349614a6dc42e7168c789` | A one-device emergency code: the shares, when their buffer grew | 1 | 0 |
| `869da5978f3cac023e9586ac3f62a87433b93eaf` | The label menu compared every label with every other; any device of the vault can sync as many as it likes | 40,000 labels: over 5 s (the test took 95 s, on a busy machine) | 0.02 s |
| `dfab87ea73c764248d75ba24798ec550fec64e04` | Copies of keys on the stack after an open, an unlock, a restore, a contribution or PBKDF2 | ML-KEM private key: 3 to 7 copies of each piece looked for; `k`: 1 after a lock | 0 |

About the last one: libcrux does not wipe the private key it expands, and wiping our copy of it changed
nothing in the measurement, because the copies are in its own frames. So the 64 KiB of stack below each of
these calls are overwritten afterwards; 32 KiB were enough on this Mac. Of its four tests two fail
before the fix. PBKDF2's states, which stand for the passphrase, were found (once and twice) by a separate
measurement and are gone after it, but the committed test does not see them on the old code. The tests run
on arm64 only. What the overwriting costs was not measured.

About opening a record: `from_json` accepts and refuses what serde_json does. A test compares the two on
every prefix of a record, six changes of every byte, and texts made to be confused with its own.

## Looked at and left

| What | Finding |
|---|---|
| Crafted emergency code | No panic found by reading; every slice follows a size check. PBKDF2 rounds from the text are held to 2^10 to 2^24: the worst is about 4 s of work (extrapolated from 252 ms at 2^20). |
| Turning down the rounds of a stored code | Refused: the count is authenticated. |
| A modified vault file | A wrapped `m` or a record that was changed does not open. |
| Records without a tag | Proposals only. A tag that does not verify is refused. |
| Error messages | A wrong passphrase and a damaged code say the same (`Decrypt`). `Malformed` depends only on what the attacker wrote. |
| `rng.rs` | The system's generator, or a panic. No seeded mode in a release. |

## What still stays in memory

- What a call returns: the app's copies of entries, and passphrases passed in as `String` by the FFI.
- A record refused half-way through its JSON: what was read until then.
- `Totp::piece_for` clones the whole code and drops it as it was (totp.rs; `harden-totp` wipes a `Totp`).
- A private key as hex while a passkey is read or written (passkey.rs).
- Signing a retirement: ML-DSA's expanded key on the stack, not measured. The session's keys are also moved
  into their box once; an unlock's stack is overwritten, `open_decoy`'s and `create_decoy`'s is not.
- Unused bytes of a value: a string that is in a register can end in an entry's padding on the heap. Seen
  once, with the test's own marker; no `zeroize` of a field reaches such bytes.
- Registers, swap and core dumps.

For others: `FileRef` (blob.rs) prints its key in `{:?}`.

## Needs the owner and a cryptographer

Nothing here was changed.

1. **PBKDF2's rounds.** 2^20 rounds of SHA-256, 252 ms here with today's software SHA-256 and 56 ms with the
   CPU's. An attacker has the latter at least, and PBKDF2 needs no memory, so graphics cards do well on it.
   The passphrase may be 8 characters. This is the open decision on raising the count; a memory-hard function
   would be a new version of the format. Readers accept up to 2^24 already.
2. **The lowest count read is 2^10.** The repository's history has only ever written 2^20, so a higher floor
   should refuse nothing real.
3. **The code's cipher does not commit to its key.** ChaCha20-Poly1305 lets one ciphertext open under several
   keys. Someone who can hand a person crafted codes and learn whether they open can test several
   passphrases with each. It needs the person to type the passphrase each time; low, but known (partitioning
   oracles).
4. **The passphrase is not normalised.** "é" can be one character or two, depending on the keyboard. A code
   made on one system could refuse the right passphrase on another. A fix has to try both forms, or old codes
   break.
5. **A code tells whether its vault has a signing root.** Without one, the last 32 bytes of the body are
   zero; a decoy's are random. Whoever has the passphrase of a code can then tell a real vault's code from a
   decoy's.
6. **ML-KEM and ML-DSA on arm64 run code outside the verified set.** libcrux's README lists portable and AVX2
   as verified, and its build script turns NEON on for every aarch64 build: every iPhone, Mac with Apple
   silicon and Android phone.
7. **P-384 has no audit** (p384, primeorder and ecdsa say so), and it is half of every seal.
8. **`derived_key` is SHA-256(label, author key)**, not HKDF as everywhere else. No attack is known to me:
   the labels are fixed and the key comes last with a fixed length. It is worth a second opinion.
9. **`HiddenKey` equality** is meant to take constant time and nothing holds the compiler to it. `subtle` is in
   the lock already. A comparison is a primitive by this work's rules, so it was left.
10. **A device's contribution to an unlock is tied to the vault, not to the session**, and the point it
    is made for never changes. One that was seen once can be used again (SPEC.md 6.4 and issue 3).
11. **Records are not padded**: the size of a record tells about how long the entry is. Also known.

## Results

`cargo test --offline --release --workspace -j 6`

| | Result lines | Passed | Failed | Ignored | Last line |
|---|---|---|---|---|---|
| Before, 336499a | 37, all `ok` | 391 | 0 | 4 | `exit 0` |
| After | 40, all `ok` | 406 | 0 | 4 | `exit 0` |

The run after was of `8a396dc`. The branch's end, `dfab87e`, differs from it only in a few lines of two test files
(items spelled out, so that they compile beside `harden-item`), and there the three new test files were run
again: 2, 4 and 7 passed, none failed. On `8a396dc` they also passed in a debug build, and
`cargo clippy -p vulti-core --all-targets` printed nothing.

With the other hardening branches: git finds no conflict with any of the 21. With the changes of
`harden-item`, `harden-totp`, `harden-merge` and `harden-cproto` applied together, the three test files
compile and pass; the others were not built with it.
