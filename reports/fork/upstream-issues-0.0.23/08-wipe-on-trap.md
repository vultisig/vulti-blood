Title: Wipe live `Secret` values when a library export traps
Labels: enhancement

**Problem**
A runtime trap skips `defer`, so a live `Secret<T>` is not wiped; its docs say so. In a program the process ends. In a library the export returns to a host that goes on
running, and the storage is neither wiped nor freed.

**Proposed behavior**
The trap path wipes the `Secret` values live on that thread before it returns to the host, with a way to register a plain array too. In 0.0.23 (f3fc22cb) and dev 76481469
it does not.

**Alternatives**
Running `defer` up to the export boundary, a larger change. Avoiding every trap while a secret is live is hard to check by hand.
An implementation as a per-thread list is commit 03f1c045 on https://github.com/vultisig/blood/tree/vulti/all-0.0.23.
