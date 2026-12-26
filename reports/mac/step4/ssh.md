# Step 4: SSH keys that two devices sign with

28 exports over `blood/sshroot` and `blood/seal/kept`: `mac/blood-ffi/ssh.blood`, `ssh_parts.blood`, `ssh_may_sign.blood`, `schema/10-ssh.toml`. The five SSH methods of vulti-ffi's `KeyShare`, `SshShare`, `SshSignSession`, `ssh_open_share` in two halves, and 14 functions about formats. **An experiment. No cryptographer has read it, no Swift was compiled.**

## The objects
| | Holds | Until |
|---|---|---|
| `Share` (`SshShare`) | the signing root's share, no vault key | it is ended |
| `Session` (`SshSignSession`) | key id, commitment, the number of a `Once` | it is ended |
| `Once`, which no caller has the number of | the two nonces and the root's share they sign with | the first `finish`, or the end of the session |

**Nonces sign once.** `finish` asks for room, reads the number of the `Once`, and *takes* it: `std.hot` gives it to one caller, its slot is wiped, its number names nothing any more. Only then is the answer looked at. The Rust keeps the root's share until the session goes; here it goes with the nonces.

| Tried (`residue_ssh.c`, both back ends) | |
|---|---|
| 88 finishes with 0 to 87 bytes of room | all "too small", nothing written, nothing drawn, the nonces still there; then it signs |
| a finish that fails (no JSON, a wrong share), then the good one | refused with SignFailed's words |
| `finish` made to trap with the nonces in its hand | the next says SignFailed; the session ends as usual; the key share still signs |
| two threads finish one session, 2,000 times | one signature each time |
| the system gives no random bytes | no session, no co-signature, no key, nothing sealed |

## Results
Vaults of three devices, of two, and of one with its codes. `mac/differential/run.sh 1 ssh`, seed 1: 71,970 cases, 14,352 damaged arguments; seed 2: 74,863 and 14,533. **On both back ends 0 wrong, 0 traps.** (A case's seed goes with the part's place in main.rs.)

- 34 of 34 broken copies caught, at least one a call. Deepest stack 44 KiB of 512, 32 of them the wipe.
- **What was reached** was counted in the cases' answers: every error of the Rust that these calls can give. Not for each call by itself: `sshShare.cosign` had no `NotEnoughDevices` and no `BadPoint`, which `keyShare.sshCosign` had (22 and 16 cases) in the same code. Not reached by any: a sealing scalar of zero, a root that a random key id moves to no point. Two made-up roots have a member's point that is none once moved by a named key.
- Random bytes are replayed: all are used, in order, and none are drawn by a call that the Rust refuses before it draws.
- Of `finish`: 810 signatures, answers changed in 32 ways, another device's answer, answers of two open sessions crosswise, other bytes than were co-signed.
- **Mixed, each side with the system's own random bytes** (a scratch program, not kept): 800 signatures over 200 vaults, half with Blood asking and the Rust co-signing, half the other way, also with shares that the one sealed and the other opened. The Rust's `aggregate` or Blood's took each, and OpenSSL verified all 800.

## What is left in memory
`residue_ssh.py` works out the nonces and the moved share from the bytes the test gives as random, apart from both implementations; 51 patterns (little, big, Montgomery, hex, JSON).

| Copies, both back ends the same | Root's share | Nonces, drawn bytes, moved share, shared x |
|---|---|---|
| key share alive; after `sshPublicKey`, `sshCosign`, `sshSealedShare`, refusals | 1 | 0 |
| a session open | 2 | 1 of each nonce |
| finished, or `finish` failed, or ended unfinished | 1 | 0 |
| `SshShare` alive, has signed / ended | 1 / 0 | 0 |
| one that does not open | 0 | 0 |
| **`finish` trapped** | **1, and 3 or 4 on the stack** | **3 of each nonce on the stack** |

The ports leave copies on the stack (`reports/crypto/sshroot.md`). Here every call with a secret runs under `scrub`, which writes over 32 KiB of stack after it (the calls go 28 deep). With `scrub` made small, 3 copies of each nonce were found after a signature, so the search does find them.

## For a cryptographer
- **What joins the ports.** The signing root's share goes from `key_shares.sed.KeyShare` to `sshroot.root.RootShare` by its parts at each call. Points and scalar are checked again on the way.
- **`may_sign`** (`ssh_may_sign.blood`, in the port's namespace) runs the port's own checks of a key package before 64 bytes are drawn, because the port takes its random bytes as an argument and the Rust draws after these checks. It is one public multiplication more.
- **While an object is lent** only copying out is done, no curve arithmetic but the points' checks. If that traps, the object is lost, unwiped: a `KeyShare` with everything in it, or an `SshShare`. A trap later loses no object, but leaves on the stack what the table says.
- **The split of the device-key callback.** `sshOpenShareBegin` gives the point, the app asks the key, `sshOpenShareFinish` takes x. Nothing is kept between. The second half makes all checks again, so other bytes than the first time just do not open. x is in Swift's memory between the two calls, as it is in the callback today. **The app must make the error itself** when the key refuses: `deviceKey(reason:)` with the text of the error the key gave, as `Adapter` does.
- `scrub` is ours, not the Rust's. Registers, copies in pieces and the kernel are not seen by the search.

## For the owner (ported as it is)
1. **The length of a sealed share tells something of the share.** The scalar is JSON, 32 numbers of one to three digits, so the sealed length gives the count of digits. It lies beside the
   quick store in the open.
2. `ssh_cosign` signs for an asker that is no member of the vault (id 9: all 84 well-formed tries answered). Such an answer makes no signature; the caller must have checked who asks, as the doc says.
3. Hex in an answer may have a plus sign: "+f" is 15 (`from_str_radix`).

## Not checked
arm64, macOS, speed, a session under Swift's lock. The library was tested without the group `codes`, which came to the base meanwhile; the case program was built without `lto`.
