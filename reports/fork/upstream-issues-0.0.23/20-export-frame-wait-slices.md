Title: [std] in a cdylib, a thread that waits on a channel inside a `scope` is woken every 20 ms for ever
Labels: bug, performance

**Problem**
`Channel.recv`, `recv_timeout` and `send`, `WaitFlag.wait_cancel` and `std.sys.Poll.Live.wait` wait in slices of 20 ms inside an `@export` frame. Every job of a `cdylib` or `staticlib` runs in such a frame (`blood_rt_run_job`), so each idle thread of a library that waits in a scope wakes 50 times a second as long as the process lives. In a program the same code sleeps. On a phone it keeps the processor from resting.

**Reproduce**
`repro/export-wait`: one task waits inside a scope, nothing comes. Voluntary context switches of the process in 2 s, 0.0.27 (635fdfc3), Linux x86-64, `--release --emit cdylib`:

| waits on | switches |
|---|---|
| nothing, the sleep alone | 6 |
| `Channel.recv` | 107 |
| `Channel.recv_timeout` | 106 |
| `WaitFlag.wait_cancel` | 106 |
| `std.sys.Poll.wait` | 106 |

**Proposed behavior**
A wait that sleeps until something comes. The slices are there because a trap skips the `defer` that unlinks the wait node. Trap unwind unlinks it by now (`std.rt.cancel_wait_unwind`, called from `scope_unwind`), and `CancelToken.wait` relies on that in an export frame already. So `park_cancel` can link its node there too, `Poll.Live` can arm its own queue's wake cell, and `WaitFlag.wait_cancel` can park on `wake` through `park_cancel`. We run it so, with tests that count the switches of a thread.

Two waits stay sliced there after that, and would need more: a socket wait of `std.sys.Net` (20 to 250 ms, rising) and io_uring. Each keeps a wake channel per thread, which a trap could leave open.

**Alternatives**
Waiting on a `std.sys.Thread` outside any scope, which gives up cancellation.
