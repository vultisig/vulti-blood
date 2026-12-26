# Tools for the move to upstream 0.0.23 (work in progress, 2026-12-26)

Nothing here ships. The report will be `../upstream-0.0.23.md`; it is not written yet.

- `use.sh`: picks one compiler, each with its own cache. `probe.sh <compiler>`: what it covers of what our fork carries.
- `probe-22.txt`, `probe-23rel.txt`, `probe-dev.txt`: its output on stock 0.0.22, on upstream's own 0.0.23 binary, and on
  upstream's dev at 20de4302 (built here, `--dev`, sha256 aae778d9ec679c7b). The first two were made before the probe of small
  inlined helpers; run apart, both give 4 calls and 3 bodies on each back end, against dev's 5 and 4: none of the three inlines them.
- `count.py`: sums the comparisons and mismatches a harness's log prints.
- `ports-23rel.txt`: every package under `blood/` as a plain static archive with upstream's 0.0.23 binary. 38 build
  unchanged. One is refused for its source: `code_import` (a new borrow check). The UI scouts want their lock file's
  toolchain pin raised. The others have no exports, or need their own build script, and were not judged by this.
- `code_import-borrow.patch`: a way past that refusal, for the session that owns `code_import`; applied nowhere. Two loop
  bodies become functions. Its 22 Blood tests pass on 0.0.23; its harness against the Rust was NOT run.

## The refusal of `code_import`: a false alarm of 0.0.23

0.0.22 accepts lines 767 and 815, 0.0.23 refuses them (`view_escapes`). The source is right: `aegis_said` and
`service_said` return owned data only. Shown by declaring both `from {}` (borrows nothing): with the patch above in
place 0.0.23 accepts that declaration, and it refuses the same one on a function that does lend. The declaration
alone does not lift the refusal; the patch does. On 0.0.22 the patched copy also passes its 22 tests.
Cause, shown on a 30-line case by building the compiler before and at it: upstream 5f749a02 (#868, in 0.0.23 and in the fork's base). See
`../upstream-issues-0.0.23/repro/issue-789/`.

## Corrections to the probes

- **The trap probe's control.** In every `probe-*.txt` it was worthless: clang dropped the planted copy. Mended (`host.c`) and run
  again on 0.0.22, 0.0.23 (built here), dev and the moved fork: the control finds its 1 copy on all four; after the trap 1, 1, 1 and 0.
- **"Small helpers in a chain" judges nothing.** `actlog` gives the same 4 calls on 0.0.23 and on the fork, whose fix it was meant to
  show. Rebuilt in `shares`, where the fault was first seen, it does not appear even on 0.0.22.
