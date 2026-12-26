# The Blood tailcat in the Mac app: it drops in, works, and takes 13.8 MB off the app

2026-12-26, Apple M5 Max, macOS 26.6, Xcode 27.2. Worktree `vulti-wip/first-mac-build` at `8e47a4c4` (Blood core in, iroh out); vulti-blood at `2c7fcf52`; fork compiler `blood 0.0.23 (#a6b7e1c4)`. An experiment; test keys only.

- **Steps 1 to 6 ran, step 5's sync not in the app itself.** One check script needed a mend for the Mac. No Swift file changed for the swap. Nothing in `blood/net` was changed.
- **Size,** `strip -x`: main executable 26,422,712 to **12,586,360** bytes, app 35,603,813 to **21,767,461**. Tailcat's own part: 15,205,868 (Go) to **1,554,539**.
- **Speed, on this Mac alone:** the app's sync code moves 1,000 logins in 0.67 s with Blood (relay), 0.82 s with Go (direct).
- **It behaves as Go's:** 494 of 494 calls the same; all four pairs talk through the public relay.
- **The app itself could not be made to sync:** it still stops at its first missing core call (`first-build-attempt-1.md`). Its sync code was timed in the test harness instead, over the Rust core.
- **One thing to look at:** Blood reads the Mac's root certificates at every connection to a relay, about 105 ms each time (below).

## Timings: beside Go when nothing is lost on the way

Milliseconds, median of five and (lowest, highest); each run a new process, load 3.6 to 4.0 at its start. **Everything on this one Mac, with a relay on it: no distance and no loss.** It says how much work each library is, not how a real network feels. Blood is **a timing copy with one line changed** ("How the timings were made").

**The app's sync code, 1,000 logins, two devices, over the Rust core. Not the app.**

| | Go, as it is | **Blood** | Go, held on the relay |
|---|---:|---:|---:|
| Route, all five runs | direct | relay | relay |
| Host starts to linked | 77 (71, 87) | **74** (69, 77) | 3,075 (3,073, 4,078) (1) |
| Host starts to all logins over | 822 (663, 929) | **668** (657, 2,101) (2) | 3,805 (3,668, 5,097) (1) |
| One save to the other device | 297 (294, 299) | **298** (296, 313) | 297 (294, 299) |

**The C interface alone:** dial, send and get back, close.

| | Go, as it is | **Blood** | Go, held on the relay |
|---|---:|---:|---:|
| Route, all five runs | direct | relay | relay |
| First dial | 3.5 (3.4, 5.6) | **1.5** (1.4, 1.7) | 4,003 (4,002, 4,004) (1) |
| 100 kB there and back | 4.5 (2.4, 5.6) | **1.3** (1.0, 2.1) | 3.3 (3.1, 6.2) |
| 1 MiB there and back | 20 (13, 36) | **11** (9, 15) | 14 (13, 18) |
| 16 MiB there and back | 309 (281, 584) | **105** (104, 313) | 168 (161, 171) |
| All closed | 0.7 (0.5, 0.8) | **0.2** (0.2, 0.3) | 0.8 (0.8, 1.1) |

(1) 3 to 4 s of it is the sandbox that refuses UDP. (2) One run of five took 2.1 s; cause not looked into. Go had runs of 2.1 s too in the baseline's own timings with this harness.

An earlier set of the second table ran at load 32 to 56 and is not used; its transfer medians put the libraries in the same order.

**The root certificates.** From `tc_server_start` to the connection arriving at the relay, unchanged library, 15 connections: **105 ms (104 to 118)**. With the roots from a file: 0.3 to 0.4 ms (three, on a busy Mac). So nearly all of it is reading the keychain's trust settings, and it is paid at every connection to a relay, not once. A real app's Blood figures above would have it on top for each device's start and first dial.


## Step by step

`V`, `A`, `H` as in the task; `T` = `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/tc`, in the place of `/tmp`. The compiler was first on `PATH` in that shell only, with `BLOOD_STD_STORE`, `BLOOD_CACHE_DIR`, `BLOOD_TOOLCHAIN_AUTO=0`, `MACOSX_DEPLOYMENT_TARGET=14.4`.

| # | Command | Wanted | Came |
|---|---|---|---|
| 1 | `$V/checks/net/libtailcat/build.sh $H/Headers $T/tc-blood` | `24 functions, ... bytes` | `build: 24 functions, 3597024 bytes`, 17 s |
| 2 | `$V/checks/net/libtailcat/mac.sh $H/Headers $T/go/libtailcat.dylib $T/tc-mac` | `494 of 494`, `all as expected` | both; one run, not repeated |
| 3 | `size.sh $H/Headers $H/libtailcat_macos.a $T/tc-blood/libtailcat.a $T/tc-size` | the size table | **the script stopped**, a Mac-only cause; a scratch copy was mended |
| 4 | archive swapped, `xcodebuild` as in `first-build-attempt-1.md` | builds | `BUILD SUCCEEDED`, 0 errors, 106 s |
| 5 | sizes, link map, timings | | below |
| 6 | `nm` of both Blood libraries | no duplicates | **none** |

**The Go library compared with** is the main checkout's dylib of 1 December, copied. It says itself `vcs.revision=b9491c13c63925af4119aca70bd21b1691ff3d5b`, `vcs.modified=false`, go1.27.4: the baseline's revision.

### Step 2, the public relay (region 301)

100 kB there and back, on each of two ports.

| Server, client | Up, s | 100 kB, s | Ping |
|---|---|---|---|
| Blood, Blood | 3.70, 0.66 | 11.02, 5.10 | 818 ms |
| Go, Blood | 3.68, 0.74 | 11.77, 3.84 | 608 ms |
| Blood, Go | 4.06, 0.66 | 2.94, 3.09 | 0 ms |
| Go, Go | 3.14, 0.00 | 0.01, 0.01 | 0 ms |

- One run each, over the internet: **not a measurement.** Go to Go is far too fast for a relay, so it went direct (inferred; `live.py` does not say).
- With a Blood client 100 kB took 4 to 12 s, with a Go client to the same Blood server 3 s. **Worth a look by the networking session**; not looked into here.

### Step 3, what each adds to an empty program

| arm64 | Archive | Adds, stripped | Program, gzip |
|---|---:|---:|---:|
| Go | 20,320,888 (universal: 39,798,656) | 15,428,584 | 5,931,033 |
| Blood | 3,597,024 | **1,645,552** | 859,455 |

- **Linker flags: it holds.** Blood links with none and then needs `libSystem` alone. Go without flags fails with undefined CoreFoundation and Security symbols.
- Go links with the app's own list too (`Security`, `CoreFoundation`, `-lresolv`); `IOKit` was not needed.
- The script's stop: `strip: fatal error: string table not at the end of the file ... Go.a(go.o)`. Apple's `strip` cannot take Go's archive (`baseline-sizes.md` found the same). The mended copy:

```diff
-    cp "$2" "$o.a"; strip -S "$o.a"
-    echo "$1: archive $(size "$2"), without debug symbols $(size "$o.a"); adds ...
+    cp "$2" "$o.a"; nodebug=$(strip -S "$o.a" 2>/dev/null && size "$o.a") || nodebug="not possible"
+    echo "$1: archive $(size "$2"), without debug symbols $nodebug; adds ...
```

### Steps 4 and 5, the app

Release, arm64, unsigned, `VULTI_RUST=YES`. Go and Blood were both built new from the same commit; only the archive differs. "Code kept" is a scratch build that keeps the app code after calls the Blood core lacks (`first-build-attempt-1.md`): the fairer total.

| `strip -x`, bytes | Baseline (1) | Go | **Blood** | Go, code kept | **Blood, code kept** |
|---|---:|---:|---:|---:|---:|
| App, sum of files | 57,768,072 | 35,603,813 | **21,767,461** | 37,827,829 | **23,991,557** |
| Main executable | 44,261,656 | 26,422,712 | **12,586,360** | 28,450,216 | **14,613,944** |
| AutoFill executable | 9,229,520 | 4,904,400 | 4,904,400 | 5,100,912 | 5,100,912 |
| *As built:* app | 77,776,280 | 50,161,125 | 35,273,941 | 53,646,629 | 38,758,485 |
| *As built:* main executable | 60,966,216 | 39,159,416 | 24,272,072 | 42,352,952 | 27,464,984 |

| Main executable, link map | Baseline (1) | Go | **Blood** | Go, code kept | **Blood, code kept** |
|---|---:|---:|---:|---:|---:|
| tailcat (2) | 15,205,868 | 15,205,868 | **1,554,539** | 15,205,868 | **1,554,535** |
| App's Swift | 8,590,875 | 6,298,016 | 6,298,016 | 8,265,614 | 8,265,606 |
| Core (Rust, or Blood) | 6,198,003 | 2,714,021 | 2,687,713 | 2,714,005 | 2,687,697 |
| iroh | 6,994,527 | 0 | 0 | 0 | 0 |
| `vulti_ffi.swift` | 659,869 | 1,003,847 | 1,003,847 | 1,013,236 | 1,013,236 |
| All file-backed sections | 38,176,798 | 25,472,788 | **11,769,489** | 27,472,328 | **13,769,073** |

(1) `baseline-sizes.md`: Rust core, iroh, Go, `RUST=NO`, target 14.0. (2) `baseline-linkmap.py` prints "libtailcat (Go)" for either: it goes by the file's name.

- **The swap alone saves 13,836,352 bytes** of the stripped main executable, and the 33.8 MB of zero-filled memory Go reserves.
- **Not like for like:** Blood's has no direct paths and no UDP yet, and the Blood core lacks calls. Both will grow.
- No linker warning on duplicates or on the deployment target.

### Step 6, two Blood libraries in one program

The core defines 189 global symbols (184 `vb_`, 5 `vulti_blood_`), the tailcat 54 (25 `tcb_`, 24 `tc_`, 5 `tcbrt_`). **None is in both.**

## How the timings were made

- **A library for timing only.** On a Mac, Blood trusts the system's roots alone and refuses `InsecureForTests`, so no relay on this Mac can serve it, and the public one was allowed one run. A scratch copy of `blood/net` has one line changed, so that `SSL_CERT_FILE` is read on macOS as it is on Linux. **It was never put in the app and is not in git.** Its speed does not include the 105 ms for the system's roots.

```diff
-    if std.os.target() is .Linux {
+    if std.os.target() is .Linux || std.os.target() is .MacOs {
```

- The relay: tailcat's DERP server on 127.0.0.1, as the baseline's, with an ordinary certificate. Go was told not to check it (`InsecureForTests`). Every process ran in a sandbox that lets nothing leave the Mac, with a time limit, and was ended by its pid. No window, no vault of the owner's.
- **"Go, held on the relay"** is Go with UDP refused by the sandbox. It waits about 3 to 4 s for UDP answers when it starts or first dials: that is the sandbox's doing, not Go's speed on a normal network.
- The sync is `baseline-time/BaselineBench.swift` in a scratch copy: the app's own sync code, two devices in one process, 1,000 logins, software keys. One line more, for both libraries: the app measures relays on port 443 only, so 127.0.0.1 is taken as answering.
- With that variant `live.py`'s full Blood-Blood test passed on the Mac, 15 of 15: 16 MiB, 16 connections at once, half-close, cancel, a closed listener, refused ports, drain. None of the task's five feared faults was seen; sleep and wake was not tried.

## For the networking session

1. **The root certificates,** read at each relay connection. Keep them between connections?
2. **Slow Blood client on the public relay** (step 2). On the relay here, without distance or loss, Blood is not slower than Go. The missing SACK and CUBIC are one candidate; not tested.
3. **No region, no start.** If the app cannot measure any relay (its probe wants HTTPS on port 443), it starts tailcat without one: Go chooses for itself, Blood fails. Known, and seen here in the app's own code.
4. `size.sh` on a Mac (diff above).

## Not done

- No sync, vault or launch in the app itself, and no signed or Intel build.
- Not tried: sleep and wake, two networks, two machines, 10,000 logins.
- The public relay was not timed; Go and Blood talking to each other was checked only there.
- Mixed pairs on the relay here: Go on a Mac cannot trust its certificate without a change to the keychain.

## State left

- **`$H/libtailcat_macos.a` is Go's again** (sha256 `8d611241181f8ddf...`). Blood's is `$T/tc-blood/libtailcat.a` (`bc9bf5dbf794549f...`): copy it over to build with it.
- Nothing committed. The worktree's tracked files are as they were. The built apps are in `$T/dd-*`, never launched and out of Launch Services.
- The timing scripts and logs are in `$T/meas`: scratch, not in git.
