# Threshold unlock and backup recovery

Run [run.sh](run.sh) with Blood 0.0.22 (#609f4152). Supply `BLOOD_SRC` as a local anomalyco/blood Git repository containing upstream commit `0d07ddcf89721ce27cff19f8a346029fc0f28937`. It defaults to `~/Dev/Vulti/blood-fork`. Pass the Vulti checkout as the first argument or set `VULTI_ROOT`. The default is the repository root. The [recorded result](run.log) used build43 at b992abfd. No user credentials, keychain data or network services are needed.

## Checked result

[The test](recovery_tests.blood) requires four separate exhaustive Blood `verify.Model` graphs to report `Proved` and checks their state and edge counts. A separate negative control deliberately grants a session after a duplicate rejection and must report `Violated`. Both tests passed.

| Participants | States | Edges | Distinct ordered pairs | Duplicate pairs |
| --- | ---: | ---: | ---: | ---: |
| 1, 4, 5 | 5 | 13 | 6 | 3 |
| 1, 2, 4 | 5 | 13 | 6 | 3 |
| 1, 2, 3 | 5 | 13 | 6 | 3 |
| 1, 2, 3, 4 | 6 | 21 | 12 | 4 |
| **Sum across fixtures** | **21** | **60** | **30** | **13** |

Each graph starts with no contributor. Selecting one contributor tests actual rejection of one partial, then remembers its index. Selecting a second tries both `VaultPublic.unlock` and `VaultPublic.restore`. A repeated ID must return `BadDeviceId` in both operations and resets the model. Every distinct pair must produce working sessions. A final abstract reset returns to the start. For n members, these edges total n + n² + 1. The graph rebuilds each attempt from the fixture's serialized key shares. It retains no unlocked session between steps.

## What actually runs

- The disposable workspace copies the original `blood/vault`, `blood/actlog` and `blood/seal` packages. The interpolation service and its wipe helper are taken directly from `mac/blood-ffi/opening.blood` under the test namespace.
- Each member runs an authentic threshold-two P-384 dealing and receives all dealers' contributions. The fixture uses a threshold-two `seal.Poly` for Shamir shares, then attaches each recipient's share. Test entropy comes from a deterministic counter stream. These keys are public test material.
- The creating session seals a sample login. The test uses `header_parts`, `seal_authored` and `frame` to build an encrypted backup containing that record, then releases the creating session. The public section is parsed from the backup. Every successful unlock and restore must authenticate the header, check the vault identity and metadata, match the ciphertext ID, open the enclosed record as authenticated and recover the sample password.
- Every distinct ordered pair also exercises rejection of a wrong epoch, an incomplete Shamir contribution set and another backup wrap under the same threshold group with a different Shamir key. Empty partial lists are rejected once per fixture.

## Boundary

The finite proof covers participant choices and repeated attempts on these four concrete fixtures. It is not a theorem over all key values or arbitrary protocol traces. Assertions on concrete backup contents and auxiliary rejection checks fail the test directly. Roles 4 and 5 represent recovery shares already available to the caller. The test does not scan a QR or picture, ask for a passphrase, exercise the real app's setup or reshare sequence, check serialization of a signing root, download blobs, merge into an existing log, or verify durable storage. The header is built by the Blood backup library. The Mac FFI host's separate header writer is outside the test. Security of primitives and erasure of secret data are independent obligations.
