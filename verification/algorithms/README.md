# Whole-operation checks against independent answers

[Recorded run](evidence.log) on build43 at b992abfd with Blood 0.0.22. Three tests passed. Two exhaustive Blood `pkg/verify` models drive the original ML-KEM, ML-DSA and TOTP package functions. The third test requires detection of eight deliberately changed expected answers.

```sh
./verification/algorithms/run.sh
```

The default checkout is the repository root. Set `VULTI_ROOT` to compare another checkout. The runner stages disposable copies, pins upstream Blood's verify package to 0d07ddcf, and downloads the NIST fixtures (about 26 MB) through the checkout's ACVP script. For a local run, set `BLOOD_SRC` to an upstream Git checkout containing that revision and `ACVP_DIR` to the directory of the 14 verified files. A partial ACVP directory is populated with missing files.

## NIST known answers

The [generator](vectors.py) matches prompt and expected results by group and test ID. Inputs come from [NIST ACVP-Server at 3adf0837](https://github.com/usnistgov/ACVP-Server/tree/3adf0837732eab0f801b387692b2db2166687208/gen-val/json-files). The runner checks the digest of Vulti's [SHA-256 manifest](../../vectors/acvp/SHA256SUMS) and the fetch script checks all 14 files. The generator rejects a changed operation count. It never calls a Vulti implementation to compute an expected value.

| Parameter set | Cases checked by the [Blood model](acvp_tests.blood) |
| --- | --- |
| ML-KEM-768 | 25 key generations comparing both keys, 50 encapsulations comparing ciphertext and shared secret, 52 decapsulations checking both entry points, 20 encapsulation-key and 20 decapsulation-key validation verdicts |
| ML-DSA-65 | 25 key generations comparing both keys, 180 exact signature comparisons, 30 verification verdicts including 6 acceptances and 24 rejections |

Both deterministic and hedged signing, internal and external message interfaces, and seed and expanded-key representations appear in the selected vectors. A length or context error cannot count as a correctly rejected signature. The port lacks the pre-hash and external-mu entry points, excluding 105 cases each. Other parameter sets are outside this suite.

## Whole and split time-based codes

[Python's HMAC implementation](codes.py) independently computes codes and time remaining. [The Blood model](totp_tests.blood) checks three hash algorithms, three digit widths, periods of 0 (default), 1, 30 and 60 seconds, and twelve timestamps up through the maximum u64. Each of the 432 cases uses a synthetic shared secret, checks the whole code, creates three pieces, verifies each alone refuses to display a code, rejects the three duplicate pairings, and checks all six distinct ordered pairs reproduce the independently expected code and countdown.

## Limits

Both graphs require exhaustive traversal, exactly one successful state, and exactly 402 or 432 action edges. Each edge starts from fresh fixture inputs. A mismatch enters a failure state. These are finite conformance results for the specified corpus. They do not establish equivalence for all inputs or sequences, the correctness of the RNG or compiler, secret erasure, cryptographic security or regulatory certification. The [separate ML-KEM decompression certificate](../cic/evidence/decode.log) covers the three supported widths. Whole-operation pCIC proofs are still open.
