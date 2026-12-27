# Part B: the primitives on the fork at 0.0.25

2026-12-27, Linux x86-64, 4 cores, clang 18.1.3. Compiler `901550667b71c4a2` (branch at `f81cf33e`), ports of `af52657`. No cryptographer has reviewed any of it; nothing ships.

| Command | Result | File |
|---|---|---|
| `ports.sh own`, 7 primitives | 213,345,974 compared, 0 wrong; 88 tests pass; counts as on 0.0.23 | `ports.txt` |
| `ports.sh clang`, the same | the same counts, 0 wrong; other library sums | `ports.txt` |
| `ct.sh` | 6 ports, 572 places, all on the accepted list; nothing on the stack after signing (frost, p256, p384) | `ct.txt` |
| NIST ACVP, both back ends | ML-KEM-768 167 of 167, ML-DSA-65 235 of 235 | `acvp.txt` |
| `broken-primitives.sh` | 7 sound libraries pass; **36 of 37 broken copies caught** | `broken-primitives.txt` |

- **The one not caught is `frost-second-carry`,** as on 0.0.22 and 0.0.23. Blood's own tests catch it here too: 1 of 17 fails, the sound source passes 17 (`frost-second-carry-blood-tests.txt`).
- Frost leaves 8 bytes of lambda c s in 1 or 2 registers, exactly as on 0.0.23 (`frost-registers.md`).
- No source of the seven was refused by 0.0.25.

**Not run:** `ct.sh` has no xchacha; the search of the stack after p256's ECDH, and for keys, mlkem and mldsa; 210 ML-DSA cases that do not apply (HashML-DSA, external mu);
broken copies with clang (the script builds them with the built-in back end only, at about 2% of the counts); arm64; speed.

**Mended:** `ports.sh` puts `reports/crypto/linux-keys-harness.patch` into its scratch copy itself. The own run was made before it had a target folder for each back end, the clang run after.
