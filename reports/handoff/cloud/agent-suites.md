# Full Linux suites on `align-agent` at `6505d9a`

2026-12-25, Linux x86-64 cloud container, 4 cores, 15 GB. **In progress**: a row without a result has not ended.
Run with `reports/handoff/cloud/suite.sh`, which now also has the parts `release`, `bindings` and `repeat`.

| Suite | Result | Mac |
|---|---|---|
| `cargo fmt --all --check` | exit 0 | ok |
| `cargo clippy --locked --workspace --all-targets -- -D warnings` | exit 0 | clean |
| everything else | running | |
