# Secrets that blood/net leaves in freed memory

2026-12-27, Linux x86-64, Blood 0.0.23, test keys. Begun by the secure session's find in `way.blood` (`../ui/secure-wipes.md`). Its probe (`blood/ui_secure/freed.c`) looks into every block at the moment it is freed; here it watched the road as a program and the C interface as an app uses it. No Mac, and no cryptographer has read it.

## Places where a freed block still held the secret

| | Before | After |
|---|---:|---:|
| **The road**, host and guest: the private key and the shared key, as text | 11 | 0 |
| the same, as bytes | 0 | 0 |
| the device's address, which has the shared key in it | 14 | 0 |
| frames, in the road's own code | 2 | 0 |
| frames, in the library under it | 8 | 2, open |
| **The C interface**: the keys as text | 6 | 0 |
| the address | 10 | 0 |

How often it is asked: `road/freed.py` and `libtailcat/freed.py` in `checks/net`, one run for each secret and side; the frames six times, as they depend on timing.

## What did it

- **A copy wiped, the thing itself left:** `way.blood`, frames that nobody took. `wait` in the library gave out a copy of what it had read and dropped the first, at every read.
- **A text that grew:** `"{...$key...}"` moves to a larger block as it grows, and the old one keeps what it had. Such texts are made in a block of their size now.
- **`std.bytes.of_str(x)` handed on as an argument:** a copy that nobody can name. A `[u8]` that lends the text does the same.
- **What a parser gives** (`str_or`, `as_str`, `from_utf8_slice`): a new text each time, wiped now where it is secret.
- `tc_free` wipes what it frees: keys and addresses go out through it.
- TCP's buffers are wiped when they grow and when a connection or a client ends. Speed with that and without: no difference outside the runs' own spread (five runs, three pairings).
  gVisor beside it again: 56 of 56 networks in each pairing with Blood, both back ends.

`copywipes.py blood/net`: 124 files, 275 wipes, 0 wipes of a copy, 0 of a clone. It asks people to read 27 wipes and 11 `x ?? ..`: read, none faulty. Its forms do not include the ones above but the first, so the probe is the better judge.

Tests: two that fail with the old form (`way_tests.blood`, `road_tests.blood`: a wipe that needs new memory wiped a copy).

## Open

- One place in the library, on either side: packets that came, on their way to the connection they are for. What the app sends is sealed by itself before it comes here.
- Not looked at: registers, stacks, swap, what the system's own libraries free, macOS, a password for a proxy, names and relay hosts (not secret), `nearest` by the C interface.
- Who calls `Road.identity`, `Road.address` or `Net.keys` gets a text of its own, and has to wipe it.
