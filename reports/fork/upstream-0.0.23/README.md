# Tools for the move to upstream 0.0.23 (work in progress, 2026-12-26)

Nothing here ships. The report will be `../upstream-0.0.23.md`; it is not written yet.

- `use.sh`: picks one compiler, each with its own cache. `probe.sh <compiler>`: what it covers of what our fork carries.
- `probe-22.txt`, `probe-23rel.txt`: its output on stock 0.0.22 and on upstream's own 0.0.23 binary. Made before the
  probe of small inlined helpers was added, so neither has that line. dev HEAD has not been probed.
- `count.py`: sums the comparisons and mismatches a harness's log prints.
