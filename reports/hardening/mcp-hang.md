# The hang in `vulti-mcp`, the id of a line too long, and the Rust relay

2026-12-25. Branch `harden-mcp-hang`, from `3f6bfc16`, tip `8261e5a51338e9c59c07a1d96734c49cd291489f`. Not pushed by its author.
The first findings are those of `reports/archive/early/helpers-2-mcp.md`, "Found in Vulti".

## State at hand-off

**Done and verified: both `vulti-mcp` defects and all five relay points.** There is no `-wip` branch and nothing uncommitted.

| Commit | Point | Fixes | Test, seen failing before |
|---|---|---|---|
| `f71b286` | hang | After two updates before one answer, the answer waited for the client's next line. Also: a full read buffer was not handed over twice. | `HelpersTest.update`, two checks |
| `84ff041` | id | The Mac found the id of a line over 1 MiB or not by timing. Now found wherever it is. | `HelpersTest.limits`, two checks |
| `2291730` | id, Rust | Such a line was answered "The Vulti app closed" and the app connection dropped. | `a_line_too_long_is_refused_by_its_id_and_the_app_stays` |
| `ec63683` | 1 | The relay read a whole line into memory (64 MiB took 100 MB). | `a_line_of_any_length_takes_no_more_memory_than_one_that_fits` |
| `ed73560` | 3 | The relay ended at a line that is not UTF-8. | `a_line_that_is_not_utf8_is_the_apps_to_answer_and_the_next_is_read` |
| `dda31b4` | 4 | For a line too long and broken, the Mac gave the id and Rust `null`. Both give `null`. | `HelpersTest.limits`, six more lines |
| `d463ccc` | 2 | The relay wiped nothing. | `nothing_relayed_is_left_in_memory_given_back`, `a_line_is_wiped_when_the_next_is_read` |
| `8261e5a` | 5 | The browser host ended at a frame over 1 MiB. Confirmed by running it first. | `tests/host.rs` |

**Not finished when stopped** (part of one background run, all optional):
- `mcp update 25`, old Swift against the final Swift. The same test ran on `84ff041`: 79 against 0 wake-ups needed.
- The memory scan of the final **Swift** helper. `dda31b4` changed `PassingId`, which keeps the id. The scan passed on
  `84ff041`, and the final Rust passed its own.
- The desktop app's `BrowserBridgeTest` and `AgentRotationTest`, which run the real relay.

**Not started:** nothing of the five points.

## How it works now

- **Bounded read (1).** The relay reads into one buffer of 1 MiB + 64 KiB + 2 bytes. A longer line goes by through a scanner
  that keeps only the id (`json.rs`, `PassingId`; the same in `apple/MCP/main.swift`).
- **Limit on the id.** At most 64 KiB of an id is kept; a longer one gives `null`, on both. Before, the Mac took up to 1 MiB.
- **Broken lines (4).** `null` is right: JSON-RPC asks for it where the id cannot be told, and lines that fit are treated so already.
- **Wiping (2).** `zeroize` was in `Cargo.lock` already; only `vulti-relay`'s own dependency list changed. Stdin and stdout are
  used without std's buffers, which cannot be wiped.
- **Not UTF-8 (3).** The line goes to the app as bytes. Replies are no longer rewritten either.
- **Browser frames (5).** Over 1 MiB: `{"ok":false,"error":"Message too large"}`, then the next is read. Over 64 MiB: the relay ends,
  as the Mac's does. The extension shows whatever `error` it is given. No format changed.
- **`agent-` and a combining mark: left as it is.** Only the extension speaks to the host, with fixed words; the only effect is
  that the app is started.
- `docs/SPEC.md` 6.22 and 8.4 say all this.

## Results

At the tip unless said otherwise.

| Run | Result |
|---|---|
| `cargo test -p vulti-relay` | 17 passed (16 and 1), 0 failed; fmt and clippy `-D warnings` clean |
| clippy for Windows x64 and Linux x64, on `d463ccc` | clean; compiled only, never run |
| `HelpersTest`, repo's harness and alone | 14 ok, 0 failed |
| Swift id finder against `RawJSON`, a third of the messages damaged | 1,000,000; 0 differ |
| Fixed Swift against fixed Rust: random lines, some damaged or not UTF-8 | 109,953 lines; the same |
| the same: lines around and over 1 MiB, in pieces, some broken | 400; the same |
| the same: sessions with an app that comes and goes, `mcp rust 300`, `host rust 300` | 0 mismatches |
| the same: 60 browser frames, 36 too large | the same |
| Memory scan of the running relay, before / after | 53 places / 0 in all 19 cases that apply to it |
| Six Swift typechecks; harness `--agent` (187 ok), on `84ff041` | 0 errors; no file of the apps changed since |

**Never run:** an Xcode or signed build, the real app, a real MCP client or browser, `--agent --mcp-helper`, the relay on Windows or
Linux, the rest of the Rust workspace.

## Rebuild and rerun

Anywhere with the crates fetched:

```
cargo test --locked -p vulti-relay
cargo fmt --manifest-path crates/vulti-relay/Cargo.toml -- --check
cargo clippy --locked -p vulti-relay --all-targets -- -D warnings
```

On a Mac, from the root of vulti-blood. `build.sh` also runs `HelpersTest` and the fuzz:

```
reports/hardening/mcp-hang-tools/build.sh VULTI_CHECKOUT OUT
python3 reports/hardening/mcp-hang-tools/pair.py 11 OUT
```

Sessions: `harness-helpers/build.sh OUT2 relays`, put `OUT/mcp` and `OUT/host` in `OUT2` as `blood-mcp` and `blood-native_host`, and
`OUT/vulti-relay` over its own. Then with `VB_HELPERS_BIN=OUT2` and `VB_HELPERS_TMP=<short path>`: `mcp rust 300 21`, `host rust 300 22`,
`mcp update 25 23`, `relay_wipe`.

## Known traps

- **The Blood `vulti-mcp` no longer matches.** It gives `null` for an id at the end of a line too long; `mcp late` and
  `mcp directed` expect that, and the new `HelpersTest` fails on it. `harness-helpers/APPS_COMMIT` still names `3f6bfc16`.
- `relay_wipe` runs programs without an argument, so the relay as `mcp` needs a small program in front that adds it. Its last two
  cases ("handed over", "pending") are for the Mac's helper only and do not end well on the relay.
- `tests/host.rs` runs only on Unix and in debug builds, where the relay takes the test socket.
- Each test that watches memory counts its own thread only.
- The commits carry `Co-Authored-By: Claude Opus 5.6`, as the lead confirmed.
