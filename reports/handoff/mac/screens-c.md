# Queue entry 22: the Swift app's own messages, recorded

**No fault found in Blood's messages: 27 kinds on both sides, 0 wrong. The raw record did not pass the screen, so `swift.txt` here has 13
values replaced by `'<N chars>'`.** All six runs end with 0; 3,648 lines.

## 1. News about the Swift app: a failed save sends the other device a file path

When a device cannot save its vault, the `error` it sends the other device holds macOS's whole error text. Twice (`key-change`, 666 and
670 characters) that was the full path of the vault's slot file. In the real app such a path would hold the Mac user's name. The file's
name is the slot's tag, 64 hex digits. It is not a key: `vaults.rs` 102 says it tells nothing about the vault's name without the device
key. The message goes sealed, to a device in the same run.

Cause: `Connection.swift` 453, `Error.reason` falls back to the error's full description. Not mended here.

## 2. The first stop, and the mend

The first pass stopped before recording. `members` is in the patch's `open` set, and strings nested under an open key are printed whole: in
automatic sync (`device_same`, `device_package`; `AutoSync.swift` 768-773, 1681, 1727-1747) that would be a phone member's identity and
65-byte key. Public keys, but keys. `screens-c/members-mend.diff` (on top of `record.patch`) shows them as lengths. The lead agent chose to
record with it; the patch as written was never run. `record.patch` itself compiled with 0 errors.

In the runs, `members` came 8 times, each `[1,2,4]`: **0 with strings**, so the mend changed nothing that was recorded.

## 3. The screen

4,855 quoted values; 13 over 24 characters, all of them an `error`'s `reason`. Two of those hold the slot tags of section 1; the other 11
are plain error sentences. All 13 were replaced. After that: none over 24, no long run of letters and digits, no path. The other names
are the harness's own. The raw file stays in scratch. The first screen looked only at whole values and missed the tags inside a sentence;
`record.sh` now looks inside them. `compare.py` read the replaced version.

## 4. Laid side by side (`screens-c/compare.txt`, 38 findings)

| Meaning in `ui/screens-c.md` | Lines | Which |
|---|---|---|
| **A fault** (fields none of Swift's, or another kind) | **0** | |
| Swift alone also sent it with | 11 | `done` 4, `roster` 3, `confirmed`, `dealing`, `dealings`, `delta` 1 each. None is `tc`, `tcs` or `addrs`: the harness has no tailcat address |
| Only Swift sent it | 12 | emergency key and its picture 9 (`emergency_*` 4, `picture*` 4, `key_checked`); sketches 2 (`sketch`, `fp`); `changed` |
| Other lengths | 14 | names 11; `delta`, `log`, and `done`'s `key` |

Outside the four: `summary` is sent by Blood only; the Swift sends `sketch` in its place to a device that reads sketches.

To look at:
- **`done`'s `key`**: 1,739 to 1,748 bytes in Swift, 1,754 in Blood. By the table this is news. Cause not traced.
- **`confirmed` without `name`**: Swift sends it when the device has no usable name (`Setup.swift` 378, `AddDevice.swift` 396).
- `delta` and `log` carry the vault's records, and the two sides' test vaults differ; not traced further.

`compare.py` does not check the order or number of messages, and says nothing of a length when the two sides share at least one.

## 5. What ran

| | Result |
|---|---|
| Six runs without the patch | all exit 0, 285 checks ok, 0 FAIL |
| Six runs with patch and mend | all exit 0, 285 checks ok, 0 FAIL |
| `compare.py` | exit 0 |

**Build** (`screens-c/build.sh`): `swiftc` as in `first-build-probe-2/harness.sh`, not Xcode, with the Debug settings' `DEBUG` and
`VULTI_RUST`, optimised, from a scratch clone at `3f6bfc16`. The Rust core, iroh and tailcat libraries were copied from the
`baseline-time` worktree (same commit). No Blood core, no stub, no cargo run.

**Safe to run, read in the source:** every device has `SoftwareIdentity`, `SoftwareQuickKey`, `MemorySecrets` and a temporary folder
(`Harness/Support.swift`); hosts are `loopbackOnly`; `TailcatNode.shared` is nil in the harness. The build has no bundle id and no team.
The runs were under `baseline-time/isolate.sb`: no keychain service, no Vulti folder, no address but this Mac's. The screen was not
watched for a macOS permission question; no run stalled.
