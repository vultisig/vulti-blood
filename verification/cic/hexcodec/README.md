# P-384 sign selection and share JSON hex digits

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `sign_mask`, cut from `blood/p384/mont.blood` (the shares copy must be the same text), and `digit`, cut from `blood/shares/json.blood`.
- **Shows:** `sign_mask` is all ones for inputs with the top bit set and zero otherwise, for every 64-bit input. `digit` gives the ASCII hex digit for every nibble in both cases.
- **Assumes:** `digit`: a nibble and one of the two step values its callers pass.
- **Does not show:** Anything else about P-384 arithmetic or the share JSON; constant time.
<!-- scope:end -->

Blood checked two total [contracts](specs/hex_spec.blood) against the production functions. [Staging](stage.py) copies each complete declaration, including its wrapping arithmetic annotation, into a small package. It also checks that the second copy of the sign function remains identical.

| Function | Domain | Result |
| --- | --- | --- |
| [P-384 sign_mask](../../../blood/p384/mont.blood) and its [shares copy](../../../blood/shares/p384_mont.blood) | Every 64-bit unsigned word | Zero below 2^63 and all 64 bits set at or above 2^63 |
| [shares JSON digit](../../../blood/shares/json.blood) | Every nibble 0–15, for either step 7 or 39 | ASCII 0–9 for values below ten, then A–F for step 7 or a–f for step 39 |

The [sign proof](proofs/sign.proof) splits the full word domain at the top bit and bounds the quotient by 2^63 in each case. The precondition is an exhaustive disjunction so neither half is excluded. The proof then computes the wrapped subtraction exactly.

The [digit proof](proofs/digit.proof) rewrites the shift and uses the kernel's `natForallLt_sound` on ten numeric and six alphabetic inputs to establish the high bit of the wrapped subtraction. It proves the resulting byte against the ASCII formula for each step. The steps come from subtracting 58 from ASCII A and a in `put_hex`.

## Reproduction

From the Vulti checkout with the [proof branch tools](../run.sh) built, run

```sh
verification/cic/hexcodec/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/hexcodec/run.sh "$BLOOD_BUILD_ROOT" . --replay
```

The first command stages current source, checks the pinned specification, produces a new certificate and checks both named theorems. The second checks the saved certificate only. See the [proof log](hexcodec.log) and [checker output](hexcodec.recheck).

A staging check rejected a temporary copy where the shares implementation shifted by 62 instead of 63. Removing two unrelated functions from the staging package left the certificate bytes unchanged.

The claims cover the two functions at Blood's L2-BIR verification boundary. They do not establish caller preconditions, whole-message serialization, hex parsing, P-384 arithmetic as a whole, timing behavior or machine-code correctness.
