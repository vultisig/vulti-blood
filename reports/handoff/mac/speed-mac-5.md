# Where 17 MB stay in use when everything has ended (queue entry 81)

2026-12-27, 18:00 to 18:09 +04, Apple M5 Max (18 cores), macOS 26.6. 10,000 made-up logins (the vault file of `speed-mac-4`), no patch. Library rebuilt from main `d01d1af4` into a new folder, because `mac/blood-ffi` changed since `speed-mac-4`: fork compiler 0.0.23, 331 functions, 9,177,768 bytes, sha256 `73499d1707e996d9...`.

## Outcome

- **The 17 MB are one block of 1 MiB for each of the 17 worker threads of Blood's thread pool: the thread's arena.** The runtime takes it when a worker starts (`std.rt.arena_block_new`, by `posix_memalign`) and frees it only when the thread ends. The workers were still there 60 s after everything had ended.
- **It is not the library's data, nor macOS's allocator cache.** With one thread the zones are back at 30.1 MB, the Rust's 30.0.
- **Little of it is real memory.** The footprint at the end is about 4 MB higher with 18 threads than with one (43 against 39), and 1.9 MB of that is the threads' stacks. The other 13 MB or so are taken but never touched.
- It is a fixed cost per thread and does not grow with the vault.

## (a) The zones line of "the log and the vault ended"

MB. Two runs each at 1, 4 and 18 threads; the zones "in use" figures were the same in both. `speed-mac-4`'s program gives the same three.

| `BLOOD_THREADS` | workers | in use | held | footprint over the start |
|---|--:|--:|--:|--:|
| 1 | 0 | **30.1** | 228.9, 232.9 | 39.1, 39.3 |
| 4 | 3 | **33.1** | 232.9, 236.9 | 40.9, 40.9 |
| 18 | 17 | **47.2** | 252.9, 244.9 | 42.7, 43.6 |
| not set (one run) | 17 | 47.2 | 252.9 | 43.8 |
| the Rust (one run) | | 30.0 | 208.9 | 34.5 |

30.0 is there at the start: the vault's file (28.9) and the program's own answer buffer (1.0).

## (b) What `heap` and `vmmap` show in the hold

| | 1 thread | 4 threads | 18 threads |
|---|--:|--:|--:|
| blocks in use, all sizes | 569 | 584 | 640 |
| of 29,632 KB (the vault's file) | 1 | 1 | 1 |
| **of 1,024 KB** (one is the program's buffer) | **1** | **4** | **18** |
| of 6 KB (a thread's own variables) | 1 | 5 | 19 |
| threads: the program's own, the workers, the pool's rescue thread | 1 | 1+3+1 | 1+17+1 |
| stacks, dirty | 192 KB | 544 KB | 2,112 KB |
| zone, dirty | 63.2 MB | 64.7 MB | 64.5 MB |
| physical footprint | 68.9 MB | 70.9 MB | 73.0 MB |

The rescue thread (`pool_rescue_main`) has no arena, so 19 threads make 17 blocks. No other size of 1 KB or more changes its count with the threads.

`malloc_history -allBySize`, 18 threads: **17 calls for 18,104,320 bytes** (1,040 KB each with stack logging on), one stack:

    thread_start > _pthread_start > std.rt.pool_thread_entry > pool_worker_run > rt_try_run > blood_rt_run_job
      > pool_worker_init_step > worker_try_enter_cap > worker_try_enter_with > arena_block_new
      > rt_host_alloc_aligned > posix_memalign

The other large entries are not in the zones' "in use" and are mostly address space, not memory:

| Calls | Bytes | What |
|--:|--:|---|
| 32 + 2 + 2 | 152,764,416 | the stacks of the 18 pool threads, 8 MiB each and a little more, reserved (`pool_posix_create_and_commit`; two calls each) |
| 16 | 16,777,216 | the runtime's 1 MiB chunk for small blocks, one for each worker that took any (`slab_chunk_new`, by `mmap`) |
| 1 | 4,194,304 | the runtime's table of handles (`hot_ensure_table`, by `mmap`) |

## How sure

- What holds the 17 MB: certain. The count follows the threads (0, 3, 17), the size fits, and the stack names it.
- That only a few MB are real: measured as a difference of footprints between runs that vary by about 1 MB, not page by page.
- Why Linux shows 0.2 MB: read in the source, not measured. There the runtime takes the same block by `mmap`, outside the allocator, so the allocator's "in use" does not count it.

## What follows

- The "in use" figures of `speed-mac-4` for Blood hold these 17 MB from the first reconcile on. Without them (`BLOOD_THREADS=1`), less the start: **at rest 63 MB, not 80 (Rust 56); locked 42, not 59 (Rust 34).**
- It explains little of why Blood's footprint is above the Rust's: with one thread it is still 136 MB at rest (Rust 121) and 209 locked (Rust 179).
- Fewer threads would give back about 3 MB of real memory at rest. What that costs in speed was not measured here.

## Not run

A count of touched pages in each block; `BLOOD_THREADS` between 4 and 18; 1,000 logins; the `--clang` library; the same inside the app. Stack logging was run at 18 threads only. Nothing needs the owner. macOS asked nothing.

`speed-mac-5/`: `zones.txt` (all runs; `old-` is `speed-mac-4`'s program), `hold-`, `heap-`, `vmmap-` for each thread count, `malloc-history-60.txt`, `hold.sh`, `mem-mac-e81.diff` (`mem-mac.diff` with the hold moved to the end), `build.log`. SCRATCH, DEV and HOME stand for local paths.
