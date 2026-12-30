# What a release program reads of its environment: the runtime's and the toolkit's variables

2026-12-30. Read on Blood `vulti/ui-0.0.27` 2a180688e, with the fork session's corrections from `vulti/all-0.0.27` 84a96f9c9. Run on Linux alone: no Mac, phone or
Windows was at hand, so every line about those is by reading. The app's own variables (`VULTI_*`) are in `reports/production/doors.md`.

**The rule**: a release program reads none that can write something out or weaken a protection.
**It does not hold for a test build**: eight variables, marked OUT below, and one more on Windows. None was found that weakens a wipe. A release build takes them away
before anything looks (the last section), which has run on Linux alone.

Who can use one: whoever sets the environment of the program, which is mostly whoever can start it as this person. On Linux and Windows such a one has other
ways already (on Linux, `LD_PRELOAD`). It matters most on a Mac, where a hardened app refuses foreign libraries but still reads its environment. On Android and
iPhone nobody but a debugger sets it, and with threads running before the first allocation the runtime reads `BLOOD_THREADS` alone.

## The runtime (Linux, Mac, Windows; `BLOOD_PROFILE_*` not on Windows)

| Variable | What it does | Writes out | Weakens a wipe | Verdict |
|---|---|---|---|---|
| `BLOOD_PROFILE_STATS_FD` | at the end, a profile to an open descriptor: counts, bytes | **yes** | no | **OUT** |
| `BLOOD_PROFILE_ALLOC_SITES` | adds each place that allocates: source line, count, sizes, return addresses, the image's base | **yes**, addresses and sizes | no | **OUT** |
| `BLOOD_PROFILE_HEAP_LIVE` | adds what is still allocated, by place | **yes**, sizes | no | **OUT** |
| `BLOOD_PROFILE_ALLOC_SAMPLE_BYTES`, `_STATS_PPID` | how often it samples; only for this parent | only with the first | no | OUT with it |
| `BLOOD_RT_LOCKDEP` | watches the order of locks | **yes**, addresses of locks to stderr, and it stops the app at a wrong order | no | **OUT** |
| `BLOOD_RT_SCRUB` | fills freed blocks with 0xDD | no | no, it leaves less | not needed: out |
| `BLOOD_RT_NOCACHE` | gives freed blocks back to the system at once | no | no | not needed: out |
| `BLOOD_RT_GUARD`, `_UNDERFLOW`, `_QUARANTINE` | each block in pages of its own, closed when freed; slow | one warning, no address | no, it leaves less | not needed: out |
| `BLOOD_THREADS` | how many threads | no | no | may stay |
| `BLOOD_BACKTRACE` | `0` keeps the list of addresses after a trap away | no: it only silences | no: a trap still wipes | may stay |

Without any variable a trap writes its place in the source and a list of return addresses to stderr. That is the default, not a switch.
`BLOOD_TASKS_STATS` has a parser and no caller.

## The toolkit

| Variable | Where | What it does | Verdict |
|---|---|---|---|
| `BLOOD_UI_FRAMES` | all desktops | writes the times of each frame to the file it names, and **empties that file first**. Times and kinds of frames follow the typing; no text | **OUT** |
| `BLOOD_UI_TEST_PASTEBOARD` | Mac | a concealed copy goes to another, named pasteboard, and the clearing looks there too | **OUT** |
| `BLOOD_UI_METAL_TRACE`, `BLOOD_UI_START` | Mac | counts and times to stderr | **OUT** |
| `BLOOD_UI_D3D12_DEBUG` | Windows | loads Direct3D's debug layer and writes its messages to stderr | **OUT** |
| `BLOOD_UI_HEADLESS_SCRIPT` | all desktops | a fixed row of keys, only for a window that is headless already; a release build opens none (below) | out with the headless window |
| `BLOOD_UI_FORCE_WARP`, `BLOOD_UI_PREFER_WARP`, `BLOOD_UI_CLEARTYPE` | Windows | the system's software renderer; how letters are smoothed | may stay |
| `BLOOD_UI_METAL_EARLY` | Mac, iPhone | when Metal starts; the iPhone's app sets it itself | must stay there |
| `BLOOD_UI_CLIP_GUARD` | Mac | the app starts its own helper with it, which clears a copied password after a crash | must stay |

**Not a variable, but found on the way**: the toolkit also reads the command line. `--headless-render FILE` draws the window without showing it and saves it as a PNG,
past the protection against screenshots. In a release build it is not reached, by reading: `in_release/by_words.blood` ends the program when anything is said to it, and
Linux lets one word through, `--remind` or an `otpauth:` link. It hangs on that one check, so it should be out of the toolkit's release build too.

## What ran

Linux x86-64. Sources in `environment/`.

1. **A small program** on 0.0.27: blocks of 48 to 200,000 bytes freed inside `std.mem.wiping`, the same freed plainly, a `Secret`, and a trap. `look.c` counts the pattern in
   all writable memory as the process ends. With each of the runtime's `SCRUB`, `NOCACHE`, `GUARD` (also with `UNDERFLOW` and `QUARANTINE=0`), `LOCKDEP` and `THREADS=1`:
   the plain blocks were found where the variable leaves them (25,357 places), of the wiped ones 33 to 38 pieces of 8 bytes, as many as without any variable. In the run whose
   places were printed all of them lay on the stack, which `wiping` does not reach. After a trap the `Secret` was gone (0), with `BLOOD_BACKTRACE=0` too; the same bytes in a plain buffer were found (8).
2. **The app's walk program**, `leftovers.py`, once without and once with each variable: 9 runs of 12 locked states each, every run ended with 0. After Lock no password, key, code,
   card number, note or file was in the memory under any of them. The known short user names stayed: at most 6 places without a variable; at most 6 with `SCRUB`, `NOCACHE`, `GUARD` and
   `LOCKDEP`; 10 with `THREADS=1` and with `BACKTRACE=0`, both after a browser's request to a locked app, where the count differs from run to run (up to 20 were seen before). This program was built with 0.0.23,
   which has the same variables; not repeated on 0.0.27.
3. **The profile**, from the same program: 312 lines, 305 of them places that allocate, `ui.Secrets.text` among them with its sizes. No content.
4. **What takes them out**, below.

Not run: the toolkit's variables, and anything on a Mac, Windows, Android or iPhone. The app was built without the runtime's switch, as there is none.

## How they are taken out

**Now: `blood/ui_app/in_release/no_switches.c`**, in every release build of the app and of its two helpers, and in no test build. A constructor takes every `BLOOD_RT_*`,
`BLOOD_PROFILE_*` and `BLOOD_UI_*` out of the environment before `main`, but for the toolkit's `CLIP_GUARD`, `FORCE_WARP`, `PREFER_WARP` and `CLEARTYPE`. `METAL_EARLY` goes
too when it comes from outside; the iPhone's app sets it later, itself. A program that the app starts does not get them either.
The names stay in the program, so `release/switches.py` runs it: started with `BLOOD_PROFILE_STATS_FD`, a release build has to write 0 bytes, and a test build some.

| Linux, 0.0.23 | release | test build |
|---|---|---|
| the shared app's program (without a window) | 0 bytes; 250 when built once more without the file | 1,695 to 2,199 |
| `vulti-mcp` | 0 | 1,044 |
| `vulti-native-host` | 0 | 904 |

The Linux app with its window was not linked here, for want of its headers; `release/linux.sh` runs the check on it.
Mac, iPhone, Android and Windows: the file compiles for each (Windows against a stand-in for its header), and each one's workspace takes it in. **Nothing ran there.** Windows' runtime has no
profile, so the check there has to be another.

Phones, from what is known of the systems and not tried: on an iPhone Xcode or `devicectl` can start an app with an environment when the app is signed for development; on Android
only a debuggable app or a developer's system takes one (`wrap.sh`, the `wrap.` property). A person's launcher hands none over on either. The file is in both all the same.

**With the next compiler**: one build constant in the runtime that cuts the readers themselves, not only `rt_knob_env`, which `lockdep_probe_env`, `pool_env_limit_mt` and the
backtrace's check go past (the fork session's reading). In the toolkit, `#ifndef` around its readers and the headless window. Then the names leave the program, they can be marks, and this file goes.
