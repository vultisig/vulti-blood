# Constant time and leftovers on stock 0.0.23, x86-64

2026-12-26. Upstream's own 0.0.23 binary, sources of the seven primitives as frozen. No cryptographer has reviewed any of it.

## Run

| Port | `harness/ct/check.sh`: places where a branch or address depends on a secret, four builds | Against the list accepted for 0.0.22 | `residue.sh`: stack after signing |
|---|---:|---|---|
| keys | 12 | the same | |
| mlkem | 93 | the same | |
| mldsa | 311 | the same | |
| frost | 8 | the same | nothing |
| p256 | 72 | the same | nothing |
| p384 | 76 | the same | nothing |

Four builds: default processor and plain x86-64, each by the built-in LLVM and by clang. `residue.sh` uses six sets of inputs. The comparison is by function and count, not
by exact place. Not run: the residue search of the ports above the primitives, and of ML-KEM and ML-DSA.

## Which functions changed

`fn_diff.py` compares each function's instructions between 0.0.22 and 0.0.23. The ports' own functions, built-in / clang (the counts differ by one, in frost):

| | Same instructions | Changed or new |
|---|---:|---:|
| frost | 59 / 60 | 15 |
| p256 | 47 | 23 |
| p384 | 43 | 24 |
| mldsa | 30 | 15 |
| mlkem | 19 | 16 |
| keys | 3 | 33 |
| xchacha | 0 | 8 |

What was read for 0.0.22 holds for the unchanged ones. About half of the changed ones are the exported C wrappers. No division in any function of a port.

## Read again

Valgrind watches only what it runs, so what it did not reach has to be read. **Read, in the changed functions that carry a secret:** every branch not reached in

- `sign_frame` of frost (both back ends), p256 (both) and p384 (clang; the built-in one has none);
- `scalar_of_digest`, `reduce_wide` and the ECDH entry of p256 and p384 (built-in back end);
- `Key.from_hex`, `KeyRef.open`, `expand` of keys and `expand_s` of mldsa (built-in back end; the nine of `expand_s` are the 256-count tests of its sampling loop).

Each tests a length, a count, a result's tag, or the state flag of an HMAC. None tests a secret's value. **xchacha,** which `harness/ct` does not cover: every conditional branch of
its four working functions, both back ends: lengths, the round counter, the outcome of opening.

**Not read again:** the exported wrappers' unreached branches; the clang builds of the second and third line above; the default-processor and plain x86-64 builds were
not read separately; Blood's `std` and runtime, where about 80 functions changed and about 120 kept their instructions with other operands (Valgrind saw those the ports
run); the moved fork's builds; the ports above the primitives; arm64.

## Broken copies

35 of 36 deliberately broken copies of the primitives are caught by the harnesses at about 2% of their counts; the seven sound libraries pass the same runs. The 36th,
`frost-second-carry`, passes the differential here as on 0.0.22, and Blood's own tests catch it (1 of 17 fails).
