# Whose is the copy on `com.apple.NSEventThread`? (`secure.md` part 11; queue entry 78)

2026-12-27, 17:42 to 17:51 +04, the Mac session. Apple M5 Max, macOS 26.6. The queue names no toolkit for this entry, so the secure probe is the one of the third run: `d07d9792`, the line on which `4c2c2f58` stands.
vulti-blood main `dc1a95b9`. One made-up text of 17 characters, brought by one event. Not committed.

## Outcome

**The copy is the system's.** It is there when no field takes the text, and Apple's own field and the Swift app have it too. **The next single key erases it.**

Copies of the text on that thread's stack:

| | What got the event | While held | After Lock | Runs with a copy after Lock |
|---|---|---:|---:|---|
| a | an `NSSecureTextField` alone | 1 | 0 | 0 of 3, **but see below** |
| b | our probe, no field in focus | 1 | 1, also after 25 s | **3 of 3** |
| c | our secret field, by Cmd+V | - | - | **not run** |
| d | our secret field | 1 | 1 | **3 of 3** |
| | then 20 keys of one letter each | | 0 | 0 of 3 |
| | then one event of 20 spaces | | 0 | 0 of 3 |
| | the Swift build, a new login's password | 1 | 1, also after 25 s | **1 of 1** |

- **(a) is not a fair "after Lock":** the field was emptied by Cmd+A and Delete, which are keys themselves and go through that thread. While held the copy is there in 3 of 3.
- **Added by me:** one key instead of twenty after Lock. The copy was gone after that first key in 3 of 3.

## Copies elsewhere

| | As UTF-16 in heap memory, 2 s and 25 s later |
|---|---|
| our probe with the field (d) | 0 (looked at after 2 s) |
| our probe, no field (b) | 0; 1 while held |
| `NSSecureTextField` (a) | **1 stays, 3 of 3** |
| the Swift build | **5 stay, 1 run** |

In no run was a copy as UTF-8 left. In ours the text is in the locked page only while it is held.

The Swift build: the experiment's test build under its own bundle id, sandboxed, with a new made-up test vault. The event went into the password field of a new login, then Cancel, then Lock by accessibility.
The field already held one letter `z`.

## `motion.sh`

| Toolkit | `motion.sh` | `motion.sh broken` |
|---|---|---|
| `d07d9792` | 35 of 35 | **7 of 8 noticed** |
| `4c2c2f58` | 37 of 37 | **7 of 8 noticed** |

**Not 8 of 8:** `forgets-too-late` is still "not noticed". The script now runs `secret_residue_tests` for it, but those tests return at once unless on Linux (`if !std.os.linux() { return }`), so on a Mac they pass whatever is broken.

## Not run

**(c), the paste.** On Cmd+V the toolkit reads the general clipboard (`blood_ui_clipboard_read` in `shell_mac.m`, in both commits). `BLOOD_UI_TEST_PASTEBOARD` covers only copies of secrets, so the probe has no
test pasteboard for a paste, and I may not touch the owner's. If that function used `mac_secret_pasteboard()` when the variable is set, (c) could run.

`secure-mac-4/`: outputs and scripts.
