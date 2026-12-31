# The gate, part by part: wall time before and after

31 Dec 2026. "Before": one after another on one machine (4 cores, 15 GB). "After": run
[52932029219](https://github.com/vultisig/vulti-blood/actions/runs/52932029219), commit `0fa84928`, each part on a machine of
GitHub's (ubuntu-24.04), all at once, no cache: **14 of 14 green, 36 minutes** from first start to last end. Every part's minutes
include making its tools: the pinned compiler is built in six of them, 7 to 9 minutes each; restored from main's cache it takes
seconds (run 52920561054). The longest part, a lot of the harnesses, does not use it, so the 36 minutes stay.

| Part | What it checks | Before, min | After, min | Counts, after |
|---|---|---|---|---|
| fast | texts, program, devices, onlooker, fast tests | 10 here | 20 | 907 of 907; 3,533 values, 0 tell |
| slow (tests) | slow tests, one after another | not timed alone | 26 | 18 of 18 |
| slow (devices) | onlooker, idle and busy | not timed alone | 22 | 9,067 and 5,534 values, 0 tell |
| slow (gate) | nothing of a test in a release build | not timed alone | 16 | 46 needles, 0 found |
| slow (walk) | walk, memory after each step, dead disk, files | not timed alone | 13 | 520 lines, 114 steps, 0 bad |
| slow (iphone) | the iPhone's entry, without a screen | not timed alone | 12 | made and opened again |
| slow (core) | root workspace against the Rust | 32 | 35 | 347 passed, 24 ignored |
| slow (vectors) | the hide vectors | 23 | 18 | 1 passed |
| others (1) to (6) | 24 harnesses outside the root | 137 | 15 to 36 | 285 passed, 8 ignored |

The app's slow part whole was 53 minutes here before the split (30 Dec, compiler 0.0.25), so slow gate and harnesses together were
about four hours one after another. The counts are those of the unsplit runs: core 348, slow tests 18, walk 520, steps 114, harnesses
285 and 8.

## The fast gate before a push (`blood/ui_app/push.sh`), on the machine of the gate's owner

Its last three landings, by the owner's note of start and end (session A, 31 Dec, not measured by this report): 17 minutes (07:59 to
08:16), about 18 (08:27 to 08:45), 10 (08:46 to 08:56, stores warm). On 30 Dec it said 16 to 20. The goal was under 30. What made
the difference between them is not known: the log has no times of the steps.

## What it does not say

- `fast` depends on how fast GitHub's machine is. In run 52920561054 four of 902 tests ran out of their time on a slow one; no answer was
  wrong. Since then the devices run before the tests, and since the seventh landing (`666d275e`) those tests have 120 seconds instead of
  30 or 60: the limit stops a test that hangs and judges no speed. Nothing is tried twice.
- `harness-nonce-residue` has no `cargo test`: "green" there says only that it compiles. So 23 of the 24 test something.
  `harness-ct` is not run at all (one port at a time, wants valgrind).
- The 24 ignored in the core: 9 want the Mac's libm, the rest are slow or measuring tests of the reference; none is Blood's failing.
- Not in these parts: Windows (its own workflow), the Mac, the phones, constant time, the proofs, anything on arm64.
- Before 31 Dec, 08:15 UTC, GitHub's runs of the app used the toolkit branch's older std. Those runs are no verdict on the app.

## What a change shows before it is taken into a landing

Beside its own tests, by the coordinating session's word:

- **What goes over a link between two devices** (blood/net, `flow.blood`, `core/auto.blood`, `core/link.blood`, `core/fetching.blood`, `core/pieces.blood`): the long run of the upgrade
  session, some 30 changes each way with deletions made on both sides, with 26.7 and with 26.9 as the other device. A short run says too little (2026-12-31).
- **How files beside the slots are written**: the onlooker with exact values, idle three times and beside other work twice, one device and two.
- **Keys and how they are handled**: the core session has read it.
- **A toolkit's new pin**: the app that needs it is on main first, or comes with it.

## Can the 24 harnesses fail?

One fault planted in each module, `scripts/check-others.sh <name>` run against it. 23 have a Blood module.

| Caught by their tests | Where |
|---|---|
| at the first place tried | mlkem, xchacha, keys, actlog, emergency, quick, seal, passkey, sshroot, shares, vault, cosign, seal3, pairing, vault3, siterules |
| at a later place | p256 (3rd), p384 (3rd), frost, mldsa, sync (2nd) |
| planted by hand | pqid (its context string), unlock ("both checks" made "either": `tampered_ed` and `tampered_p256` failed; the run was cut by a time limit before P-384 ended) |

For 13 of them the very first fault fell in a file copied from another module and was refused by the copy check in the build; the
table is about the faults after that, in the module's own code. The places no test caught, read one by one: signing in p256 and p384
where a value is zero with a chance of about 2^-256 (verifying a zero is tested); a bit in frost and in sync where the change gives the
same result; a line of mldsa that belongs to ML-DSA-44 and is not compiled for ML-DSA-65. That is my reading of the code, not a proof.
One fault in each says that a harness can fail, not that it would catch every fault.

## The relay of the part `asks`

`checks/net/iroh/app/gate.sh` runs iroh-relay 1.7.0, the project's own program for Linux x86-64, fetched from
https://github.com/n0-computer/iroh/releases/download/v1.7.0/iroh-relay-v1.7.0-x86_64-unknown-linux-musl.tar.gz and held before it runs by the
SHA-256 of that file, 5bae9cb4a5cc08a727d2dc8cb1572908daf1311db60daff863b60cb021f53704 (of the file as we got it on 2026-12-31; the project gives no
sum beside it). It is for this test alone: nothing of it is in what the apps ship (decision 59).
