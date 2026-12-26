<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** objc: blocks and autorelease pools cannot be used in a forked task

**Problem**
Code that waits for macOS (a file panel, Touch ID, a Vision request) belongs in a task, so that the window goes on drawing. Such code needs a block and an autorelease pool, and `fork` refuses both: `worker_violation: the worker reaches extern service objc.BlockSys, which is not declared shareable`. `objc.Runtime`, which the pool needs, has the same declaration. Seen on 0.0.23; unchanged on dev (889cf9f7).

**Proposed behavior**
`BlockSys` and `Runtime` are declared `shareable extern service`. `_Block_copy`, `_Block_release`, `sel_registerName` and `objc_getClass` may be called on any thread, and each thread has its own stack of pools. If a pool's token must not reach another thread, making `PoolToken` impossible to send keeps that rule.

**Alternatives**
`dispatch_async_f` with a `@c_fn` that opens all its services itself. It works, but the thread is then outside `scope`: nothing joins or cancels it.
