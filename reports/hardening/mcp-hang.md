# The hang in `vulti-mcp`, and the id of a line too long

2026-12-25. Branch `harden-mcp-hang`, from `3f6bfc16`, tip `2291730`. Local, not pushed.
The findings are those of `reports/helpers-2-mcp.md`, "Found in Vulti".

## Commits

| Commit | Fixes | Test, failing before |
|---|---|---|
| `f71b286` | After two updates before one answer, the answer waited for the client's next line. `Lines.handOver` now reads only what the earlier helper handed over, never stdin. | `HelpersTest.update`: "two updates before one answer" |
| same | When the first helper had read all it can hold, the second did not hand over and the line failed. One more byte of room lets it see the end. | same: "nor is a line lost when what goes over twice is as much as there can be" |
| `84ff041` | The id of a line over 1 MiB was found or not by timing. It is now found wherever it is in the line, while the line goes by (`PassingId`). | `HelpersTest.limits`: ten lines whole, and each cut three ways |
| `2291730` | `vulti-relay mcp` answered such a line with "The Vulti app closed", dropped its connection to the app, and later sent a needless `list_changed`. It now refuses it as the Mac does. | `a_line_too_long_is_refused_by_its_id_and_the_app_stays` |

## Decisions

- **The id is returned wherever it is, not `null`.** With `null` a client cannot tell which call was refused, and
  that call waits. `null` is left for a line with no id of its own. The Rust already found it anywhere.
  An existing check (3 MiB line, id at the end) wanted `null` and now wants the id; `docs/SPEC.md` 6.22 says so too.
- **`agent-` and a combining mark: left as it is.** Only Vulti's extension can speak to the host, and its types are
  fixed words. The app knows no such type. The only effect is that the app is started. The Safari handler has the same line.
- **The hand-over pattern is nowhere else.** The Swift browser host and the Rust relay neither exec nor read ahead of an answer.
- `RawJSON` lost its `cut` option: nothing used it any more.

## Results

| Run | Result |
|---|---|
| `HelpersTest.swift`, by the repo's harness (`--helpers`) and alone, `-O` and `-Onone` | 14 ok, 0 failed (10 checks before) |
| `cargo test -p vulti-relay` | 10 passed, 0 failed; fmt and clippy `-D warnings` clean |
| Six Swift typechecks, `VULTI_RUST` off and on | 0 errors; 36 / 40 / 12 / 10 / 14 / 0 warnings, the numbers earlier reports give |
| Repo's harness `--agent` (uses `RawJSON` in the app) | 187 ok, 0 failed |
| `PassingId` against `RawJSON`, random messages in random pieces | 1,000,000; 0 differ |
| `mcp twice`, before / after | waits / answers |
| `mcp late`, before | id found 11 of 20 in one piece, 0 of 20 with a pause |
| `mcp late`, after | 40 of 40 |
| `mcp update 40`: blank lines needed to wake it, before / after | 79 / 0 |
| `mcp swap 40` (old and new hand over to each other), `mcp pending` | 0 mismatches |
| `mcp directed`, `sessions 150`, `update 40`, before against after | 8, 6 and 3 differ; every one printed is `null` before and the id after |
| `mcp rust 150`, fixed Swift against fixed Rust | 0 mismatches; also the same on 6 lines too long |
| `relay_wipe`, fixed helpers | 0 left in every case |

The harness programs were the ones already built, with the old Swift helper in the place of "swift" and the fixed one
in the place of "blood". The machine was heavily loaded (load over 100).

## Not run

- An Xcode build, a signed build, the real app, a real MCP client.
- `--agent --mcp-helper` (the helper through the app's own check).
- The relay on Windows and Linux; the rest of the Rust workspace, which was not touched.
- The harness was built from a scratch copy without the file-protection option, the Tailcat test and the iroh test.

## Open

- **The Blood `vulti-mcp` now differs**: it always gives `null` for an id at the end of a line too long. `mcp late` expects
  that, and the new `HelpersTest` would fail on it.
- The Rust relay still reads a whole line into memory before it refuses it, does not wipe it, and ends at a line that is not UTF-8.
- A line too long that is also broken JSON: the Mac gives the id if it was whole before the break, the Rust gives `null`.
- The Rust browser host ends at a frame over 1 MiB; the Mac's refuses it and goes on (read, not run).
- The commits carry `Co-Authored-By: Claude Opus 5.6`, not the Fable 5.2 line the task gave: Opus 5.6 wrote them.
