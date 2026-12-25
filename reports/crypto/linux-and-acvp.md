# The primitive ports on Linux x86-64, and NIST's ACVP vectors

EXPERIMENT, 2026-12-25. Nothing here ships and no cryptographer has reviewed any of it.

## State

- Done: NIST ACVP for ML-KEM-768 and ML-DSA-65, Blood and libcrux: every applicable case passes (167 and 235 cases per side).
- Done on linux-x64 with 0 mismatches and the Mac's counts: `keys`, `mldsa`, `frost`.
- Running: `p256`, `p384`, `mlkem` differential tests, more broken copies, speed.
- For the owner: see the end (`keys` harness needs `linux-keys-harness.patch`; NIST's vectors miss two bugs our own tests catch).
