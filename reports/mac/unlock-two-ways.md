# Two ways to a far shorter unlock with many logins, for the owner

2026-12-31, core session. NEITHER IS BUILT. Both are wanted only if a real phone turns out too slow (Mac queue 177). Figures of today: `unlock-many.md`.
Opening one login costs 0.32 ms on one thread of the cloud machine; four fifths of it are one multiplication on the curve P-384.

## 1. Faster formulas for the curve

**What.** The same result, reckoned another way. The port uses the formulas of the Rust's crate, which are right for every pair of points and so have no special
cases. The usual ones for this curve need about a third fewer multiplications.

**What it gives.** Reckoned, not measured: 25 to 30 % less for each login; 10,000 logins on four cloud threads 0.75 s and not 1.0. It helps everything else that uses the
curve too. Nothing stored and nothing sent changes, and a released app sees no difference.

**What it costs.** The usual formulas go wrong in a few cases, such as a point added to itself. These have to be shut out without the time telling anything of the key. That is new
cryptographic code, which a cryptographer has to review. A mistake there could give a wrong key, or tell a part of one.

**My advice.** Only if a phone misses the goal by a little. It cannot make a wait of ten seconds one of one second.

## 2. The opened logins kept once more, under one key

**What.** Today each login is sealed for itself, so that a locked device can add one without a key; each is opened for itself at every unlock. The device could keep, beside that, all
logins it has opened as one piece, sealed with one key that is reckoned from the unlocked vault. At the next unlock it opens that piece, and one by one only what is new.

**What it gives.** Reckoned, not measured: some tens of milliseconds for 10,000 logins, on a phone too. The first unlock on a device, and the first after a lot has come from another one, stay as slow as now.

**What it costs.** A new thing stored on the device: a few megabytes at 10,000 logins, written at each save. To be answered before anything is written, with a cryptographer:
- From what is its key reckoned, so that the device alone, stolen and locked, opens nothing more than today?
- What becomes of it when the vault changes its keys, or a device is removed? An old piece must open with nothing.
- The decoy must have one as well, of the same look and written at the same moments, or its absence tells which vault is which.
- A login that was deleted must be gone from it with the next save.

Released apps would pass it over; it is never sent to another device.

**My advice.** The only way that surely gives a slow phone 10,000 logins in under a second. Worth its price only if somebody has so many: at 1,000 logins the wait is a tenth.
