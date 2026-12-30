# WireGuard replay window: index expressions, and two hand-written decision models

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `since` and four index expressions, cut from `blood/net/wireguard`. And `blood_take`, `go_take`, `advance`, `track` and others: models written by hand in `model.blood`, one after each implementation. Constants are read from Tailscale wireguard-go at a1800e9c5305; two Blood and three Go files are pinned by SHA-256.
- **Shows:** The index expressions are division and remainder by 64 and 128 and a one-bit shift. The two models return the same decision. In the `track` model an accepted counter is not accepted again.
- **Assumes:** Authentication and the tested bit are inputs shared by both models. The history theorems assume that the bit and the high-water mark follow the model's transitions: that an accepted bit stays set while live.
- **Does not show:** That `Window.take`'s ring writes behave as the bit model, that Go's `ValidateCounter` is `go_take`, or anything about the AEAD, key selection or timers. The 524,288-decision run in `test.log` is a test, not part of the certificate.
<!-- scope:end -->

This compares two hand-written decision models, one after each implementation, and proves arithmetic facts about index expressions cut from the Blood source. The implementations are Vulti's [replay window](../../../blood/net/wireguard/replay.blood) and [receive path](../../../blood/net/wireguard/tunnel.blood), and the [Tailscale wireguard-go filter](https://github.com/tailscale/wireguard-go/blob/a1800e9c5305c94f5e6b13a0d279bde30fe70bf8/replay/replay.go) and [receive path](https://github.com/tailscale/wireguard-go/blob/a1800e9c5305c94f5e6b13a0d279bde30fe70bf8/device/receive.go). The [source guard](stage.py) checks SHA-256 [pins](pins.json) for all five input files including Go's constants. It checks that both receive paths check successful decryption before replay admission and handle rejection before promoting a pending key.

## Checked results

The [producer log](evidence/tailcat_port.log) records 85 receipts. Thirteen total contracts contribute 78 verification conditions, and seven [theorems](replay.proof) cover ring arithmetic and histories. Four modular calls close within the same certificate. The [independent checker](evidence/tailcat_port.recheck) checks all 20 named results.

* The two [decision models](model.blood) agree for any 64-bit high-water mark, counter and age in milliseconds, either authentication result and either value of the selected bit after clearing. A packet requires successful authentication, age at most 180,000 ms, a counter below 18,446,744,073,709,543,423, distance at most 8,128 behind the newest counter, and a previously unset bit. A failed authentication or expired key leaves the modeled high-water mark unchanged.
* The production elapsed-time helper and extracted block, slot, offset and one-hot expressions are checked for every 64-bit input. Any two live counters sharing a slot and bit are equal. Advancing the window cannot clear the slot of a prior counter that remains live. The two clear counts agree for every block distance. Every newly reached block maps to a slot covered by the capped loop, including jumps of more than 128 blocks.
* In the per-key history model, observing one fixed counter suffices. Once accepted it stays marked or permanently too old. The duplicate theorem rules out a second successful admission at any strictly later step. It assumes sequential high-water and observed-bit transitions satisfying the checked postconditions. Resets start a new history.

## What remains outside the proof

The Go and Blood runtime comparison below exercises the original loops. The formal proof uses a reviewed translation of their decision branches. It assumes equal key selection, time samples, authentication results and selected-bit observations. Go compares a word with the result of setting a bit. Blood tests the bit before OR. The translation projects these operations to the selected Boolean bit. The proof does not connect every array write, mask update and loop iteration to the observed-bit history. The [postconditions](replay_spec.blood) use mathematical natural arithmetic. Their sums are logical bounds. No signature, cipher, timer scheduling, concurrent receive queue, peer callback or inner packet routing property follows from these results.

The implementations differ in physical reset. Blood clears all 128 words. Go clears only slot zero and clears later slots as blocks are reached. The coverage theorem explains why newly reached slots are cleared. The post-reset arrays may differ. Go also measures time with finer granularity. Age parity assumes a shared elapsed millisecond value.

## Runtime comparison and reproduction

[Go](oracle.go) executes the original Filter.ValidateCounter and packs eight decisions per byte. [Blood](compare.blood) checks every decision against the original Window.take in the same order. The [run](test.log) covered 524,288 decisions across four resets, repeated counters, large jumps, both sides of the 8,128 threshold and the exclusive message limit. This is a finite comparison, with no network traffic or keys. It does not exercise decryption.

From this directory, use the pinned module in the Go module cache or set WIREGUARD_GO_SRC to the unpacked module root. Set BLOOD_NET to override the Blood v0.0.23 executable for runtime tests. Replay only requires the certificate and stock checker.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```
