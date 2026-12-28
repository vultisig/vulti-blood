# Constant time after the size climb: base 9ae045b2 against tip 50fe1aa8

2026-12-28, on the M-series Mac. Nothing committed; no cryptography source changed. `SCRATCH/e100/b/base` and `SCRATCH/e100/b/q` are the two linked programs compared.

## Verdict

**Safe to merge as it is, as far as constant time goes.** No secret-handling function of the tip was found with a branch, a division or a table lookup that depends on a secret and that the base did not have.

- **Read:** the 68 functions of the 165 on the list that handle a secret. A script listed each branch, division and indexed access of the tip that has no like in the base, with what it is computed from, and those were read one by one. The whole listing was opened for about ten functions. What changed is what the compiler put in line, how far it unrolled loops, and copies.
- **Run:** 24 operations of both linked programs, stepped one instruction at a time with 4 made-up secrets each. The tip leaves a trace that depends on the data only where the base does, and every answer was the same.
- **Not covered:** image code, JSON readers and most code outside the 896 (below). This is evidence, not a proof.

## Counts

| Base to tip, by name | All | Handles a secret | JSON text a share may pass through | Picture code | Public data only |
|---|--:|--:|--:|--:|--:|
| Differs | 123 | 47 | 10 | 30 | 36 |
| Gone | 18 | 10 | 2 | 4 | 2 |
| New | 24 | 11 | 4 | 3 | 6 |

`functions.tsv` has all 165, one line each, with counts and what the difference is. "Gone" functions are in line in their callers; "new" ones were in line before.

- No division in any of them in either program, picture code aside.
- A stricter comparison, which also compares constants' addresses, finds 138 differing instead of 123. The extra ones are mostly hash and cipher functions whose constant table lies elsewhere; a few call another copy of the same helper.

## Functions one might worry about

| Function | Conditional branches | What the new ones test |
|---|---|---|
| `mlkem.decaps_internal` | 6 to 15 | The hash's own state flags and fill length; the hash's last step is in line now |
| `mlkem.ntt`, `encode_bits` | 3 to 4, 4 to 5 | A loop counter; the width `d`, a constant |
| `seal3.ready_one` | 4 to 10, and 8 indexed accesses | The length of a copy that is in line now |
| `s384.Dealt.release` | 0 to 5 | The number of shares to wipe |
| `sed.key_share_of` | 42 to 50 | JSON kinds, list lengths, "is this number under 256" |
| `seal.open_with_device` (one of two) | 3 to 4 | An argument's length, and whether the key agreement succeeded |
| `gcm_open_hw` (new; was in `AesGcmKey.open`) | 120 | Lengths, whether the hardware is there, and accept or refuse once the whole tag is compared |

None of these depends on the value of a secret.

**The same in base and tip, so not a reason against the merge:** a share written as JSON (`c384.put_scalar_json`, `c256`) is written as decimal digits, and the JSON readers branch on the characters. Neither is constant time.

## The repositories' own tests

| Tool | What it proves | Here |
|---|---|---|
| Fork's `ct-test` | Nothing yet: the branch holds a design, no code | Cannot be run |
| `tools/ctgrind`, `harness-ct/check.sh` and the harnesses' `taint.py` (Valgrind) | No branch or address on marked secrets, on the paths run | x86-64 Linux only; not run |
| `tools/binsec` | The same for all paths of small functions | x86-64 Linux only; not run |
| `harness-ct/tools/static_arm64.py` | Counts branches, divisions, indexed accesses and selects; not which depend on a secret | **Run on both programs**, from a scratch copy that reads names from the link map |
| `secret-lint` | Reads source, not machine code | Same source, so no difference possible; not run |

The Valgrind and binsec tools also build each port as a library of its own. The source is the same at both commits, so they would not see this difference on Linux either.

`static_arm64.py`: 878 functions in both, 706 with the same counts, 172 not. Branches went up in 23 and down in 42, divisions up in none. Those that went up are in the table above, or work on public data, JSON or pictures (`static-arm64.txt`).

## The trace

`trace.c` is loaded into a scratch copy of the program, calls one of its functions before `main`, and steps it by the debugger's interface. For each instruction it hashes the next address, the address loaded or stored, and the operands of a division. An instruction whose hash differs between secrets is flagged. `trace.txt` has every line.

| Operation | Base | Tip |
|---|---|---|
| ML-KEM decapsulate (fixed ciphertext; accept against refuse), encapsulate | none | none |
| P-256 sign, P-384 sign, P-256 key agreement | none | none |
| FROST commit and sign; both share dealings (`s384`, `sed`) | none | none |
| `seal` and open; AES-GCM open with 128 and 256 bits, and with a bad tag | none | none |
| TLS P-256, X25519 and private key; NaCl shared key | none | none |
| ML-KEM key generation; TLS hybrid keys and shared | 26 places | 26 places: sampling from the public seed |
| ML-DSA key generation | 57 | 57: sampling by rejection, as the standard has it |
| ML-DSA sign, four secrets that need one try | 23 | 23: `pack_hint` and `sample_in_ball`, which work on the signature |
| ML-DSA sign, secrets that need different numbers of tries | 1,457 | 1,470: the number of tries shows, as the standard allows |

- The sampling rows also show that the tool catches branches and addresses that depend on data. Its division check was never triggered: this code has no division.
- 102 pairs of runs gave the same answer in base and tip.
- **Limits:** four secrets an operation, and only the paths these inputs take. It sees no timing inside an instruction, and system libraries are not stepped.
- The program's own reading of its process arguments, and the sizes passed to `malloc`, are left out of the table: the first varies from run to run.

## Not judged

- **Picture code** (37 of the 165): it draws or reads the picture a key is hidden in, and branches, divides and looks up by pixel in both programs. No claim either way.
- **JSON readers** (16): they branch on the text in both; not compared branch by branch.
- **Outside the 896.** The list of 896 leaves out cryptography that changed too: `tls`, `wireguard`, `nacl`, `secure`, `emergency`, `pairing`, `quick` and others. In a wider set, which also holds plain app code, 442 functions changed, 175 are new and 165 gone (`outside-896.tsv`). The TLS and NaCl operations above were traced. For `wireguard`, `emergency`, `pairing`, `genpass` and the key functions, only the new branches and lookups were looked at in part, and none on a secret was found that the base lacks. The rest was not read.

## Cause, and building the cryptography apart

**Both steps cause it, about equally.** Functions with other machine code, by step: step 2 (one network layer) 63, step 3 (one sort) 73, steps 4 to 6 together 9, step 7 none.

The compiler shares functions over 256 object files by name, by who calls them most and by size. A change elsewhere moves functions between files, and the optimiser then puts other things in line. Of the functions that kept the same neighbours, none changed its size in steps 2 and 3.

**There is no such build setting today.** A trial change of the compiler (`apart.diff`, two files) gives the cryptography's packages object files of their own:

| | As it is | Apart |
|---|--:|--:|
| Same machine code, base against tip | 755 of 878 | **884 of 886** |
| The tip's program, signed | 14,228,512 | 14,294,176 (**+65,664, 0.46 %**) |

- The two left are `s384.dkg_finalize_from` and `s384.reshare_finalize`: `p384.times` is in line in one and called in the other. Why was not traced. 7 more are gone and 13 new by name.
- **It does not bring back today's base code.** Base built apart has only 409 of 777 functions the same as base built as now. It would keep the code still from then on, after one more check like this one.
- Ten traced operations give the same answers when built apart. Instructions run changed by between -8 % (`seal`, P-256 agreement) and +3 % (opening); time was not measured.
- The package names are written into the trial. The compiler's own tests were not run with it.

So: merge without it, and take it up as a compiler change of its own if the cryptography's code should stay still between releases.

## Not run

- Valgrind, ctgrind and binsec: they need x86-64 Linux.
- No window was opened and the owner's apps were not touched. Once, by a mistake in a script, the scratch copy's own `main` ran without arguments: it printed its usage line and ended.

## Files

In `size-climb-ct-mac/`: `functions.tsv`, `outside-896.tsv`, `static-arm64.txt`, `trace.txt`, `apart.diff`, `apart-same.txt`, and the scripts (`cmp.py`, `slice.py`, `trace.c`, `ops.h` and their helpers). The scripts use scratch paths and the header files that `mig` makes from `mach_exc.defs`. The trial's compiler and builds are in `SCRATCH/e102`.
