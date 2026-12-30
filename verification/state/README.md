# Vault state assurance

Run [the parent runner](../run.sh) from the workspace. It stages the selected checkout in a temporary Blood workspace using [stage.sh](stage.sh). No real vault or credentials are required. The source files for `vault`, `emergency` and `actlog` are copied unchanged. The `app` package contains just the original autolock rule. The temporary `vaults` manifest omits native linking for the pure name and QR checks. Its device key service is never invoked. Tests run in the `vpstate` package.

## What passed on build43

Two [Blood graph checks](state_tests.blood) demand a `Proved` verdict and exact counts. Both call the port's code in the exploration. The counts describe finite abstract inputs and their assigned data, not the entire implementation state.

| Implementation | States / edges | Checked property |
| --- | --- | --- |
| `emergency.export_members` | 8 / 32 | For each subset of devices 1–3, prepend any ID 1–4 to the sorted export list ending in 4. The result must be the sorted union with exactly one recovery ID. This covers duplicate and out-of-order additions in that input form. |
| `actlog.backup.header_parts` and `read_header` | 16 / 64 | Toggle each of four public fields between two fixtures. The opened header must report OtherVault on any changed entry or retirement key. Rewrapping alone must preserve acceptance and the creation time. The test uses an empty log, a valid public point in the header and a byte-different point as a comparison value. It starts after header decryption. |

Six additional test groups call the implementation directly. Exhaustive enumerations apply only to the stated domains.

| Area | Evidence | Limits |
| --- | --- | --- |
| Recovery keys | Every byte-valued ID, picture key input lengths 0–255 with fixed contents, one-device roster | Does not validate picture extraction, passphrase handling or recovery share reconstruction. |
| Automatic locking | Four flow/prompt combinations at eight idle times, including equality on both cutoffs | Clock, scheduling and persistence are outside this test. |
| Backup length checks | 4,098 public lengths crossed with eight sealed lengths | No proof of parsing arbitrary files, ownership checks, AEAD or blob recovery. |
| Create, unlock, decoy and codes | One synthetic vault and its decoy. Test mutual ownership exclusion, decoy opening and refusal of the real vault as its decoy. At threshold two, reject zero, one, duplicate and stale contributions before interpolation. Exercise all 256 co-signer IDs crossed with all eight deleted, local-only and fixed-code flag combinations for one TOTP fixture. | The interpolation service traps if reached. No successful threshold unlock is attempted here. Code checks cover eligibility, recipient and stripped names. They do not verify code arithmetic or all quick-store behavior. |
| Vault slots | Normalization for lengths 0–66 of a repeated ASCII character, NUL exclusion in those names, QR round trips for accepted names, one mixed-case example | Neither all Unicode inputs nor device-backed blind slot derivation are covered. |
| Participant IDs | All 65,536 ordered byte pairs against the nonzero and distinct rule in `vault.shares.check_ids` | Does not decide who is authorized or validate longer rosters. |

## Remaining work

The app uses additional copies, native bridges and state transitions. A check of `blood/vault` alone cannot be attributed to those paths. Prioritize real two-share unlock and restore with each supported device and recovery combination, then key rotation and revocation across reloads. Test create and commit under interruptions, including both recovery artifacts and decoy persistence. Cover lock and erase at session exit.

Review `blood/ui_app/core/{keys,setup,stored,session,keychange,renew,code_asks,backup,quick}.blood`, `blood/{keys,unlock,vault3,device,shares,picture_key,quick,totp,code_import}`, and the corresponding platform integrations separately. Decoy contents may intentionally include selected entries. A UI isolation test must use the configured inclusion policy. Separate sync and merge tests address other operations. Recovery guarantees require all these boundaries and their composition.
