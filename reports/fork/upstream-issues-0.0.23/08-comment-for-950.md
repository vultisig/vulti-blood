Comment-on: 950
Status: DRAFT, not cleared. Line 1 names the issue, line 2 is this status, the rest is the comment.

A narrower step that may not need the language decision discussed in #1058: on the trap path of a library export, wipe the `Secret` values that are live on that thread, without running `defer` at all.

We keep a per-thread list: a `Secret` adds its storage when it is created and removes it when it is wiped, and the trap path overwrites whatever is still listed before control returns to the host. A plain array can be registered the same way. Nothing is freed and no user code runs, so it does not change what a trap means; it only covers the case where a host process goes on running after an export trapped.

On 0.0.23 (f3fc22cb) and dev 76481469 a trap inside an export leaves such a value in place, as #5040 also shows. With the list, our test finds none left. Tested on Linux x86_64 only.

An implementation is commit 03f1c045 on https://github.com/vultisig/blood/tree/vulti/all-0.0.23, in case it is useful as a starting point.
