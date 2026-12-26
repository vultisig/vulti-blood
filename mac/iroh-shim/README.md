# iroh for the hybrid app: vulti's own `crates/vulti-net`, unchanged

Decision 32. The app never reached iroh through UniFFI: at 3f6bfc16 it links this small Rust library with a C header of its own.
So there is no new crate here, only what builds, links and checks that one. An experiment; no cryptographer has reviewed it.

| File | What |
|---|---|
| `build.sh` | builds the static library from a checkout of vulti; stops if the crate is not the one of 3f6bfc16 or its functions are not `symbols.txt` |
| `link.patch` | for the app branch at `8e3283f7`: the macOS link settings that `mac/swift/drop-in.sh` takes out. **Not needed any more:** `mac/swift/drop-in.sh --keep-iroh <checkout>` sets the same lines. Kept to show what they are |
| `same-names.sh` | no global name in two of the app's libraries |
| `check/check.py` | two devices through the C header against the same calls in Rust; `--broken` for the faulty copies. Linux, root, loopback alone |
| `check/relay.py` | the relay for that check, and for nothing else: it verifies no one |
| `check/size.sh` | what the library adds to a program |

Report, Mac steps and parity: `reports/handoff/mac/iroh-shim.md`.
