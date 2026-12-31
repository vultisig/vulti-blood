Title: [rt] Windows: an idle pool is woken about 6 times a second, because `std.rt.proc_cpu_ns` is always 0 there
Labels: bug, performance

**Problem**
While a pool job sits in a C call that the runtime is not told of (a message wait, `Sleep`), the pool's rescue thread probes the process now and then. When the process uses next to no CPU time it lengthens its sleep, from 460 ms to 5 s. On Windows it never does: `std.rt.proc_cpu_ns` returns 0 for Windows, which `pool_idle_cpu_quiet` reads as "no reading", so every probe counts as busy. A program with a window that waits for messages inside a `scope` keeps waking for as long as it is open.

Seen with 0.0.27 (635fdfc3); the line is unchanged on `dev` (bcd86f0af).

**Reproduce**
Build for `windows-x64`, run, and count the wakings of its threads for 5 s from the third second on. Counted here under Wine 9.0 on Linux, as the growth of `voluntary_ctxt_switches` per thread: the rescue thread has 32. The same shape on Linux, with `usleep`: 2.

```blood
shareable extern service Win { fn sleep_ms(ms: u32) = "Sleep"; }

fn main() {
    provide { std.tasks.PoolTasks, std.sys.Clock.Live, Win } {
        let ch = std.sync.Channel.new<u64>(4u64)
        scope {
            let a = fork { let _ = try ch.recv() }
            let b = fork { Win.sleep_ms(14000u32) }
            std.tasks.Task.join_ok(move b)
            std.sync.Channel.close(ch)
            std.tasks.Task.join_ok(move a)
        }
        std.sync.Channel.release(move ch)
    }
}
```

`package.blood`:
```blood
Package {
    name: "wk"
    version: "0.1.0"
    ffi: Ffi { symbols: ["Sleep"] }
}
```

**Proposed behavior**
`proc_cpu_ns` answers on Windows from `GetProcessTimes`: kernel and user time, in units of 100 ns. Windows charges CPU time by the clock tick, so a young process can truly read zero; told as 1 it is not taken for "no reading". With that the same program has 4 wakings in the 5 s.

**Alternatives**
Let the rescue thread lengthen its sleep when there is no reading, as it does when the reading is low. That also covers targets without a process clock, but a busy process would then be sampled less often there.
