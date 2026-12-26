# Step 4: setup, reshare, and a device's part of an unlock

15 calls against vulti-ffi at `3f6bfc16`: `mac/blood-ffi/sessions.blood`, `schema/9-sessions.toml`. No port was changed. **Nothing differs.**
An experiment: nothing ships, no cryptographer has reviewed it, no Swift was compiled.
New objects: `mac.sessions.Setup` and `mac.sessions.Reshare`. New `KeyShare`s are `mac.key.Key`; a setup's device 1 keeps the dealt `k` in its own.
## Results
`mac/differential/run.sh 1 sessions`, each seed on Blood's own back end and on clang (sha256 of the libraries `30d74b3c…`, `669299a1…`):
seed 1 43,685 cases and 5,133 damaged arguments, seed 2 44,306 and 5,232, the calls of `key_share_*` on every new share among them. **0 wrong, 0 traps.** Built beside `ssh` and `codes` (136 functions). All random bytes are replayed and used up.

| Call | Cases, seed 1 | What the Rust answered in them |
|---|---|---|
| `setup_session_new`, `_two_devices`, `_one_device` | 360, 388, 383 | ok, bad id, bad point |
| `setup_session_members`, `_dealing` | 433, 446 | ok, closed |
| `setup_session_share_for`, `reshare_session_share_for` | 1,339, 3,427 | ok, bad id, closed |
| `setup_session_finalize` | 4,122 | ok 886, unreadable JSON 354, no share of k 209, missing 284, bad dealing 863, bad share 320, bad point 18, bad frame, closed |
| `reshare_session_new`, `_dealing` | 4,443, 1,340 | ok, not enough devices, bad id, no share of k, bad point, closed |
| `reshare_finalize`, `new_keys_finalize` | 832, 832 | all, below |
| `add_device_finalize`, `emergency_finalize` | 936, 1,930 | all, below |
| `key_share_partial_unlock` | 6,480 | ok 1,675, bad challenge, bad id, bad point, no share of k, closed |

- "All" of the last steps: ok, unreadable JSON, no share of k, not enough devices, old epoch, bad id, bad member set, missing, bad dealing, bad share, another vault key.
- **Branches** are known by the answers above, counted from the cases, not by a counter in the Rust. Not reached: a new member's public share that is the identity in the four last steps
  (`BadPoint`; reached in the setup, by the same port function), and a failing random source, where the Rust panics and this gives `VB_NONE`.
- Rare draws are forced: a zero in each place where a constructor or the unlock draws, and constants that sum to zero on either curve.
- **Mixed, end to end** (`examples/sessions_mixed.rs`, one program with both libraries, each with random bytes of its own): 96 setups, all 8 mixes of Rust and Blood in each
  of the 3 kinds, and 288 reshares after them. 1,112 shares had their vault's one key. 2,144 pairs of members were tried: where the Rust dealt `k` (half the setups) each opened the vault, one part from Blood and one from the Rust.
  Where Blood dealt it no vault can be made yet, so there each pair was checked to give one `k`.
- **Broken copies:** 23 of 23 caught, at least one a call.
- **Deepest stack** 115 KiB of 512; 96 of them are the overwriting described below.
## What is left in memory
`residue_sessions.c` gives the library known random bytes, so every secret made of them is known: 353 patterns (hex text, big, little, Montgomery) of polynomials, nonces, `k`, parts and
shares. A planted draw was found first. The same on both back ends:

| | off the stack | on it |
|---|---|---|
| sessions and shares alive | one copy of each secret they hold | 0; up to 3 of a share after `public_shares` and `vault_public_key`, which are key.blood's |
| sessions ended; shares ended | 0 | 0 |
| a finalize refused (bad share, bad dealing, another's shares), a constructor refused at its last draw | 0 more | 0 |

Three leaks of this file were found and mended. **Shares stayed on the stack** after their end, up to 9 copies in all, since they are moved by value: each call with secrets now does its work
in a function that is not inlined and then overwrites 96 KiB (blood/unlock's `cover_stack`, the core's `off_the_stack`), and so does `object_end`. **New values take old stack bytes along** in fields
that are not set: a `ReshareSession`'s slot had `k` and `k_j`, and a part of `k` outlived a new share in the freed list of its root. The stack is now overwritten between the steps. The last one showed in
one build of four, so **run this search again on each new build**; other objects may have the same. Not seen: pieces under 16 bytes, registers, the kernel.
## For a cryptographer
- **What joins the ports here:** the order of the draws (P-384 dealing, `k`, Ed25519 dealing); the sum of the parts of `k` (`+` mod n); a scalar of `k` carried between two ports' types by its 32
  bytes; whether there is a root dealing at all (every dealing has `sign` and every dealer's part has `s`); the context of a root made in a reshare (`sshroot.root_context`).
- **What an object holds, until it is ended:** a setup, its polynomials on P-384 and Ed25519, and device 1's for `k`; a reshare, the same three, whose constants are the weighted old shares.
  `finalize` and `share_for` do not end them. A setup's proof nonces are wiped in the constructor.
- **A trap while an object is lent** loses it unwiped: in `share_for` and `dealing` the session's polynomials; in `reshare_session_new` and `partial_unlock` the key share (`x_j`, `k_j`, the
  root's, a dealt `k`). `setup_session_finalize` copies what it needs first and works on nothing lent. A trap also leaves that call's stack as it is.
- No callback is split here.
## For the owner (the Rust, ported as it is)
1. **One dealer that leaves out `sign`, or one part without `s`, gives a share with no signing root, and no error.** The code means it for older versions. The next reshare then makes a new root, so the
   vault's SSH keys change; and if only one member's part lacks `s`, only that member has no root.
2. A wrong part of `k` is not noticed by `finalize`; there is no commitment to `k` (`pq_share.rs` says so). It shows at the next unlock.
3. `partial_unlock` works out the whole proof before it says "no share of k".
## Not checked
arm64, macOS, speed, two threads on one object. `Partial` is written here but read by no call of this group, so its reader is not made. The dealt `k` is in the object (seen by the residue test, once,
device 1 only) but no call uses it yet. A device given twice in `shares_for_me` is refused as a bad frame: Swift's dictionary cannot hold one.
