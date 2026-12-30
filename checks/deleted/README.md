# Deleted checks

`run.py` takes each check that refuses something out of a port, one at a time and one condition at a time, and runs the port's
harness against the Rust on the rest. A check whose deletion no test notices is printed as SURVIVED.

    . env of the machine; python3 checks/deleted/run.py mldsa,mlkem,p256,p384,frost [lanes]     about 40 minutes with 3 lanes

* `mldsa/refused.rs` and `mlkem` read NIST's and Wycheproof's vectors only with `--include-ignored`; this runs without them.
* TIMEOUT is a harness that did not end: the port went into an endless loop without the check, which is noticed.
* A check that survives is not always a gap: many are made twice, or cannot be reached. The list with the reason for each is in
  `reports/review-2026-12-30/core.md`.

`harness-mldsa/guards.sh` is the other way round: the rounding functions stop outside their domain, and every test must pass.
