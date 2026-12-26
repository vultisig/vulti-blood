Comment-on: 950
Status: CLEARED by the coordinator, 26 Dec: checked against the thread by the posting session, each sentence run or read by the fork session (repro/trap-claims).

A narrower step that may not need the language decision discussed in #1058: when an export traps, wipe the `Secret` values that call left live, without running `defer`. It does not fix the leak reported here; it only covers what stays in memory while the host keeps running.

We keep a per-thread list: a `Secret` adds its storage when it is created and removes it when it is wiped, and each entry carries the export depth it was added at. The trap path overwrites the entries added inside the export frames it unwinds, before control returns to the host. An entry still listed when its export returns normally passes to the caller's depth, so a value kept from an earlier call (in a `Handle`, say) is not touched by a later call's trap. A value created in the trapped call is zeroed even if it had already been stored somewhere that outlives the call. A plain array can be registered the same way. Nothing is freed and no user code runs.

Not covered: copies of the value outside the `Secret`, heap data behind a `Secret<Vec<u8>>`, registers, secrets that another thread created, crash signals.

On 0.0.23 (f3fc22cb) and dev f80a1fe2, a trap inside an export leaves a live `Secret` in place. #5040 shows the same for a plain buffer whose wipe is in a `defer`. With the list, our test finds none left. Tested on Linux x86_64 only.

An implementation is commit 03f1c045 on https://github.com/vultisig/blood/tree/vulti/all-0.0.23, in case it is useful as a starting point.
