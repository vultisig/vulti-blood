# Fuzzing what comes from outside

Which entry points there are and who can reach them: `reports/fuzz/surfaces.md`. What ran and what it found: `reports/fuzz/status.md`. Linux x86-64, clang 18 with its runtimes (Ubuntu's
`clang-18` and `libclang-rt-18-dev`), Rust, Python 3, Blood 0.0.22 for `core` and 0.0.23 for `net`.

Coverage: Blood compiles through the clang that `BLOOD_CC` names, and `fzclang` is one that adds `-fsanitize=fuzzer-no-link`. No change to Blood. `--asan` adds Blood's own.

| Program | What it holds | What stops it |
|---|---|---|
| `core` (`build.sh`) | the Mac app's library and the real vulti-ffi `3f6bfc16`, both with coverage (the Rust in its core and JSON reader, `rustc-cov`) | another answer, length or number of random bytes than the Rust's; a trap; a panic in the Rust; a hang; a memory fault |
| `net` (`net/build.sh`) | the packages of `blood/net` and the client of iroh's relay, driven by `net/net_fuzz.blood`: steps of messages, some sealed with the harness's keys, so that they are read past the first check | a trap; a promise that does not hold (what is read, written and read again is the same; bounds; no path to a wrong certificate); a hang; a memory fault. **No original beside it**, so a reading that is merely wrong goes unseen: `twin` |
| `twin` (`net/build.sh` with `FZ_TWIN=<tailcat v0.8.0's clone>`) | seven parsers of `blood/net` and their originals in Go (`net/twin`: tailcat, tailscale, `crypto/x509`, `net/http`, `httpproxy`) | another reading. Blood may be stricter; where it is known to be looser, `known` in `twin.go` says so |
| `help` (`help/build.sh`) | vulti-agent's MCP over `harness-helpers`' made-up vault; the relays' JSON finder beside serde_json | a trap; a reply that is not one line of JSON-RPC; a password nobody granted; another member than serde's |
| `app` (`app/build.sh`, after `build.sh`) | what the app reads itself: a phone's watch, the other device that helps to add one, a message in pieces (`app/wrist.blood`); the browser extension's messages, and every kind of answer made of the page's own texts; messages between devices, `main/roster.json`, a slot's text, the names of its files in the app group's two folders, a backup's public head, a scanned text with the envelope `VULTI-RESTORE-1:`, a note | a trap; an answer that is no JSON; an agent's fill given to a caller no browser started |
| `img` (`FZ_IMAGE=<pkg/image of the toolkit> img/build.sh`, Blood 0.0.23) | the picture decoders of Linux and Windows and the app's steps after them. `img/compare.py` lays the pixels beside Pillow's (libpng, libjpeg-turbo, libwebp); `img/bombs.py`: small files that say they are large. `cut` with `FZ_EVERY=1`: a JPEG broken off at every place | a trap; another size than the probe says; a picture over the limit; a copy that reads differently |
| `pkg` (`pkg/build.sh`, Blood 0.0.23) | `blood/pkg_zxing` and the card reader's parts between its networks (`blood/pkg_ocr`). `pkg/compare.sh` gives the corpus's pictures to the real ZXing | a trap; a drawn code read as another text; a code hurt within its limit and not mended; another answer than ZXing's |

`core` takes the case helpers of `mac/differential` as they are (`core/build.rs`): each calls the Rust and says what Blood must answer.

```sh
checks/fuzz/build.sh; checks/fuzz/net/build.sh
target/mac-cases/release/vb-mac-cases 3 1 codes > RAW/codes      # and the other parts: mac/differential
checks/fuzz/seeds.py RAW WORK/corpus; checks/fuzz/net/seeds.py WORK/corpus
FZ=record FZ_SEEDS=WORK/corpus/record:200 target/fuzz/core       # for record, package, backup, handshake, dealing, sync as well
checks/fuzz/run.sh WORK -j 4 -s 300                              # all of them, without an end; -b for one of them
checks/fuzz/tally.py WORK
checks/fuzz/keep.sh WORK                                         # the smallest corpus that reaches as much, into corpus/
FZ=sync target/fuzz/core WORK/found/sync/crash-...               # one input again
checks/fuzz/found.sh                                            # every fault found, again: red until mended
checks/fuzz/broken.sh core WORK/seeds 45                             # planted faults, broken.txt
```

A finding goes to the coordinating session by message with its smallest input (`-minimize_crash=1`), and becomes a test in `found/` only once it is known to be Blood's alone.

Until the fault in `found/irohnode` is mended, some of the kept inputs of `irohnode` stop on it too: other devices reset their streams in them.
