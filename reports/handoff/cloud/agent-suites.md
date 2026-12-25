# Full Linux suites on `align-agent` at `6505d9a`

2026-12-25, Linux x86-64 cloud container, 4 cores, 15 GB. **In progress**: a row without a result has not ended.
Run with `reports/handoff/cloud/suite.sh`, which now also has the parts `release`, `bindings` and `repeat`.

| Suite | Result | Mac |
|---|---|---|
| `cargo fmt --all --check` | exit 0 | ok |
| `cargo clippy --locked --workspace --all-targets -- -D warnings` | exit 0 | clean |
| Rust, debug: `cargo test --locked --workspace --no-fail-fast` | exit 101: 776 passed, 2 failed (the two known ones in `protocol_wipes.rs`), 15 ignored | not run |
| Long convergence test | 1 passed, 108 s | |
| Kotlin bindings made again, as CI does | the same file, sha256 `4a968ce2...` | same |
| `tests/agent_tools.rs`, 10 times | 30 passed each time, no flake | |
| Android unit, switch on / off (`-x :vault:checkNativeLibs`, ONNX stand-in) | 39, 0 failed / 39, 0 failed | 39 |
| Engine test, switch on: all / retireddecoy / item | 1 of 1494 failed (a 4,000 ms limit, machine at load 10 to 17; to be rerun alone) / 107 ok / 112 ok | 1494 / 107 / 112 |
| Desktop on and off, engine off, Rust release, `AgentRotationTest` 10 times | running | |

An independent review (`agent-review.md`) found this commit not fit to merge. These suites do not contradict it: they only say what the existing tests say.
