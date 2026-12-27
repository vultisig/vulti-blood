# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**Findings so far: none.** The runs are young; the tables below say how young.

## Can it fail?

Planted faults, `checks/fuzz/broken.txt`. First round: 3 of the first 4 caught; the fourth, in the Wi-Fi code, was **missed** after 154,777 inputs in 60 s: its target asked some 20 functions for each input.
That target is now eight. The second round is running.

## Runs

To come, by `tally.py`.

## Not fuzzed

- Frames of the local network and the plain hello (`road/pipe`, `ui_app/core/link`), the helpers (native host, `vulti-mcp`, the agent, the browser's messages), the app's own notes, the HTTP proxy's answer.
- Pictures with a key in them (`picture_key`), emergency keys (slow by design), unlock pieces, vault slots.
- `net` has no original beside it here: a difference from Go would not be seen. `checks/net/*` compare with Go on inputs of their own.
- TLS after a finished handshake, and with X25519MLKEM768.
- arm64, macOS, the fork's compiler, the built-in back end: this is clang 18 on x86-64 alone.
