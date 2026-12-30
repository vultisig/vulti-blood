# Mac verification for the cloud session

2026-12-25, 10:31–12:17, on the owner's Mac (arm64, macOS 26.6, Swift 6.4.2),
by the session that wrote `main-session.md`. Verification only: no code was
changed, nothing was committed in the Vulti repository, nothing pushed but
this file. Every result below was run to its end unless it says otherwise.

**In short**
- `vulti-wip/align-agent` at `6505d9a`: the six typechecks and every single
  section of the Apple harness pass, unmodified, switch on and off —
  including `net-lab`. **The whole run fails, on and off, every time (3 of 3
  on, 1 of 1 off), at one agent check:**
  `FAIL  a new access ends the rotations of logins not in it`.
- `harden-mcp-hang` at `8261e5a`: helper test, id fuzz, Swift-against-Rust
  pair and memory scan pass. **`mcp update 25 23` exits 1 with 6 of 25
  sessions differing** (reference side: the Swift of `2291730`).
- Blood `vulti-mcp`: all four optional runs pass.

## Setup, and where it departs from the request

- Worktree `W` = `/Users/dev/Dev/Vulti/worktrees/agent-verify`, detached at
  `wip/align-agent` = `6505d9a1e5a956510bb01f31838d065947bed852` (as expected).
- `jna-5.17.0.jar` copied from the main clone into `W/bindings/kotlin-smoke/lib/`.
- Logs went to a scratch folder `S` of the session
  (`/private/tmp/claude-501/s/599319929471/scratchpad/verify`), not `/tmp/ap`
  and `/tmp/real`. They are on the Mac only.
- **Prerequisite not in the request:** `apple.sh` and `real.sh` link
  `W/target/debug/libvulti_ffi.a`, absent in a new worktree. Built first, as
  the last line of `core.sh` does:
  `cd W && . scripts/env.sh && cargo build --offline --locked -j 8 -p vulti-ffi -p vulti-host` → exit 0, 44 s.
- `VB_IOS=/Users/dev/Dev/Vulti/vulti/bindings/ios` (read only).
- Screen: unlocked at the start and end of 3 and 4 (checked through `ioreg`);
  the display was kept awake with `caffeinate -d`. No log holds
  "Operation not permitted".
- Load: about 100 for a while during step 1 (an iOS simulator running
  VultiPhone, not this session's, and the end of other sessions' work);
  2 to 12 during steps 2 to 6.
- `W` was clean before and after every run (`real.sh` prints `worktree after: []`).

## 1 and 2. `apple.sh`: typechecks, and the harness on a scratch copy

`cd vulti-blood/harness/agent-tools/suites && VB_IOS=… bash apple.sh W S/ap on` (then `off`), commit `6505d9a`.

| Typecheck | on | off |
|---|---|---|
| Mac | exit 0; 0 errors, 36 warnings | exit 0; 0 errors, 36 warnings |
| Phone | exit 0; 0 errors, 40 warnings | exit 0; 0 errors, 40 warnings |
| AutoFill | exit 0; 0 errors, 12 warnings | exit 0; 0 errors, 12 warnings |
| Share | exit 0; 0 errors, 10 warnings | exit 0; 0 errors, 10 warnings |
| MacAutoFill | exit 0; 0 errors, 14 warnings | exit 0; 0 errors, 14 warnings |
| Watch | exit 0; 0 errors, 0 warnings | exit 0; 0 errors, 0 warnings |

Harness build exit 0 both ways; helpers NativeHost and MCP build exit 0.

- **on:** 32 of 33 sections exit 0 (2,501 ok). `--cosigner` exit 1, 56 ok:
  `FAIL  watch: a session that ends while both are in front opens again`
  (the known flaky check; load was about 100). Rerun `./harness --cosigner`
  five times: **5 of 5 passed**, 90 ok each.
- **off:** 33 of 33 sections exit 0 (2,534 ok), `--cosigner` 90 ok first time.

## 3 and 4. `real.sh`: the harness itself, unmodified

`bash real.sh W S/real-on on` (11:04–11:28) and `bash real.sh W S/real-off off` (11:38–12:00), commit `6505d9a`.
Both print `6505d9a1e5a956510bb01f31838d065947bed852, protection options in the sources: 31`, `build exit 0`, `helper NativeHost exit 0`, `helper MCP exit 0`.
Tailcat and iroh tests are left out by the script (stand-ins), as before.

- **on:** 38 of 38 sections exit 0 (2,702 ok in sections); **`whole` exit 1, 842 ok.**
- **off:** 38 of 38 sections exit 0 (2,701 ok in sections); **`whole` exit 1, 841 ok.**
- `net-lab`: 33 ok, exit 0, on and off. It prints its known gap, not a
  failure: `GAP   a save in a vault of 1,500 logins takes 1099 ms with nothing linked (limit 150 ms)` (on);
  off: 1006 ms, and `each save, linked, takes 1181 ms`.
- Neither known flaky check failed in 3 or 4.

### The failure in `whole` (new; not one of the known flaky pair)

Last lines of `run-whole.log`, switch on (off is the same from `an access kept…`):

```
--- agent: a password on a site the login did not have
ok    a new site: the user is asked, with the login as they knew it, and the agent told so
ok    no answer: nothing is filled
ok    yes: the new site gets the fill
ok    and is not asked about again
ok    back on a site it had: nothing to ask
ok    a yes is used up when the login leaves; a no is not asked again
ok    a new access does not take the new site for the user's
ok    an alternate site added since waits for the user
ok    allowed, it gets the fill
ok    a relaunch keeps the sites the login had
ok    an access kept without them is not taken on
FAIL  a new access ends the rotations of logins not in it
```

The check is `apple/Harness/AgentTest.swift:261`:
`check(leftFill == nil && leftWaiting == 0 && leftSaid == "No such rotation.", …)`.
The log does not say which of the three was false. The run stops there, so
**nothing after the agent part of the whole run executed, on or off.**

Reruns, switch on, same binary, to tell flaky from repeatable (nothing changed):

| Command (in `W`) | Result |
|---|---|
| `harness --helper helper-NativeHost --mcp-helper helper-MCP` (whole), twice more | exit 1, 842 ok, same FAIL: **3 of 3 fail** |
| `harness --agent`, five times | exit 0, 206 ok: 5 of 5 pass |
| `harness --agent --mcp-helper helper-MCP` | exit 0, 209 ok |
| `harness --agent --helper helper-NativeHost` | exit 0, 206 ok |

So it is repeatable, in both paths, and only when the agent tests run inside
the whole run — after whatever the whole run does before them. Switch off was
run once as a whole (failed the same way) and not rerun. Not investigated
further. For comparison: on `align-core` `3f6bfc1` the whole run passed with
1,867 ok (on) and 1,866 (off).

### Sections, all four runs

| Section | 1 scratch on | 2 scratch off | 3 unmodified on | 4 unmodified off |
|---|---|---|---|---|
| sites | 8 ok, exit 0 | 8 ok, exit 0 | 8 ok, exit 0 | 8 ok, exit 0 |
| import | 116 ok, exit 0 | 116 ok, exit 0 | 116 ok, exit 0 | 116 ok, exit 0 |
| list | 131 ok, exit 0 | 131 ok, exit 0 | 131 ok, exit 0 | 131 ok, exit 0 |
| long-list | 56 ok, exit 0 | 56 ok, exit 0 | 56 ok, exit 0 | 56 ok, exit 0 |
| fitted | 7 ok, exit 0 | 7 ok, exit 0 | 7 ok, exit 0 | 7 ok, exit 0 |
| auto-lock | 4 ok, exit 0 | 4 ok, exit 0 | 4 ok, exit 0 | 4 ok, exit 0 |
| auto | 474 ok, exit 0 | 474 ok, exit 0 | 474 ok, exit 0 | 474 ok, exit 0 |
| health | 31 ok, exit 0 | 31 ok, exit 0 | 31 ok, exit 0 | 31 ok, exit 0 |
| fill | 57 ok, exit 0 | 56 ok, exit 0 | 57 ok, exit 0 | 56 ok, exit 0 |
| signing-root | 17 ok, exit 0 | 17 ok, exit 0 | 17 ok, exit 0 | 17 ok, exit 0 |
| share | 220 ok, exit 0 | 220 ok, exit 0 | 220 ok, exit 0 | 220 ok, exit 0 |
| key-change | 64 ok, exit 0 | 64 ok, exit 0 | 64 ok, exit 0 | 64 ok, exit 0 |
| add-device | 5 ok, exit 0 | 5 ok, exit 0 | 5 ok, exit 0 | 5 ok, exit 0 |
| emergency | 118 ok, exit 0 | 118 ok, exit 0 | 118 ok, exit 0 | 118 ok, exit 0 |
| agent | 206 ok, exit 0 | 206 ok, exit 0 | 206 ok, exit 0 | 206 ok, exit 0 |
| records | 90 ok, exit 0 | 90 ok, exit 0 | 90 ok, exit 0 | 90 ok, exit 0 |
| relay | 44 ok, exit 0 | 44 ok, exit 0 | 44 ok, exit 0 | 44 ok, exit 0 |
| items | 70 ok, exit 0 | 70 ok, exit 0 | 70 ok, exit 0 | 70 ok, exit 0 |
| files | 83 ok, exit 0 | 83 ok, exit 0 | 83 ok, exit 0 | 83 ok, exit 0 |
| locked-inbox | 69 ok, exit 0 | 69 ok, exit 0 | 69 ok, exit 0 | 69 ok, exit 0 |
| locked-drop | 58 ok, exit 0 | 58 ok, exit 0 | 58 ok, exit 0 | 58 ok, exit 0 |
| backup | 81 ok, exit 0 | 81 ok, exit 0 | 81 ok, exit 0 | 81 ok, exit 0 |
| behind | 4 ok, exit 0 | 4 ok, exit 0 | 4 ok, exit 0 | 4 ok, exit 0 |
| join-steps | 11 ok, exit 0 | 11 ok, exit 0 | 11 ok, exit 0 | 11 ok, exit 0 |
| two-device | 128 ok, exit 0 | 128 ok, exit 0 | 128 ok, exit 0 | 128 ok, exit 0 |
| one-device | 51 ok, exit 0 | 51 ok, exit 0 | 51 ok, exit 0 | 51 ok, exit 0 |
| rename | 20 ok, exit 0 | 20 ok, exit 0 | 20 ok, exit 0 | 20 ok, exit 0 |
| refresh | 20 ok, exit 0 | 20 ok, exit 0 | 20 ok, exit 0 | 20 ok, exit 0 |
| cosigner | 56 ok, exit 1 | 90 ok, exit 0 | 90 ok, exit 0 | 90 ok, exit 0 |
| codes | 121 ok, exit 0 | 121 ok, exit 0 | 121 ok, exit 0 | 121 ok, exit 0 |
| login-asks | 56 ok, exit 0 | 56 ok, exit 0 | 56 ok, exit 0 | 56 ok, exit 0 |
| decoy-retired | 15 ok, exit 0 | 15 ok, exit 0 | 15 ok, exit 0 | 15 ok, exit 0 |
| helpers | 10 ok, exit 0 | 10 ok, exit 0 | 10 ok, exit 0 | 10 ok, exit 0 |
| card-scan | not in this script | not in this script | 28 ok, exit 0 | 28 ok, exit 0 |
| wifi-scan | not in this script | not in this script | 6 ok, exit 0 | 6 ok, exit 0 |
| id-scan | not in this script | not in this script | 63 ok, exit 0 | 63 ok, exit 0 |
| ssh | not in this script | not in this script | 37 ok, exit 0 | 37 ok, exit 0 |
| net-lab | not in this script | not in this script | 33 ok, exit 0 | 33 ok, exit 0 |
| whole | not in this script | not in this script | 842 ok, exit 1 | 841 ok, exit 1 |

`helpers` in 1 and 2 is `--helpers` with the helpers `apple.sh` builds.

## 5. `harden-mcp-hang`

Worktree `/Users/dev/Dev/Vulti/worktrees/mcp-hang-verify`, detached at
`origin/harden-mcp-hang` = `8261e5a51338e9c59c07a1d96734c49cd291489f`. From the root of vulti-blood.

| Command | Result |
|---|---|
| `reports/hardening/mcp-hang-tools/build.sh <worktree> S/OUT` | exit 0. `HelpersTest`: 14 ok, `all checks passed`. Fuzz: `1000000 messages: 0 differ; 427159 with an id; 333334 damaged, 271201 of them no JSON` |
| `python3 reports/hardening/mcp-hang-tools/pair.py 11 S/OUT` | exit 0. `random lines, a third damaged, some not UTF-8: 109512 lines; 36525 answers; same: True`; `long lines in pieces: 400 same: 400 {'null too large': 114, 'id too large': 70, 'id no app': 69}`; `browser host, 60 frames, no app: same: True 29 too large` |
| `harness/helpers/build.sh S/OUT2 relays` (for the sessions) | exit 0 |
| `mcp update 25 23` | **exit 1: `6 mismatches`** — see below |
| `relay_wipe` (memory scan) | exit 0, `0 wrong`, every case `0 after` |

For the last two, as `mcp-hang.md` says under "Sessions": `OUT/mcp` and
`OUT/host` were put in `OUT2` as `blood-mcp` and `blood-native_host`, and
`OUT/vulti-relay` over its own; `VB_HELPERS_BIN=S/OUT2 VB_HELPERS_TMP=/tmp/vbh`.
So in these two runs the programs labelled "blood" are the **final Swift
helpers of `8261e5a`**, and `swift-mcp` is the Swift of
`harness/helpers/APPS_COMMIT` = `22917303` (it was `3f6bfc16` when
`mcp-hang.md` was written; the pin moved at hand-off). The memory scan
therefore covers the final Swift `vulti-mcp` and host: 0 left in all cases,
including `id of a line too long`, `late id of a line too long`,
`handed over` and `pending`.

### `mcp update 25 23`: output

```
DIFFERS session 2: … stdout 2146706 and 2146706 bytes, exits Some(0) Some(0), cuts 2 2
  swift-mcp {"jsonrpc":"2.0","id":16.5,"error":{"code":-32600,"message":"Message too large: 1 MiB at most"}}
  blood {"jsonrpc":"2.0","id":null,"error":{"code":-32600,"message":"Message too large: 1 MiB at most"}}
DIFFERS session 10: … stdout 2373686 and 2373686 bytes …
  swift-mcp {"jsonrpc":"2.0","id":5e-7,"error":{…"Message too large: 1 MiB at most"}}
  blood {"jsonrpc":"2.0","id":null,"error":{…"Message too large: 1 MiB at most"}}
DIFFERS session 11: … stdout 6817 and 6810 bytes …
  swift-mcp {"jsonrpc":"2.0","id":[918,	true],"error":{…"Message too large: 1 MiB at most"}}
  blood {"jsonrpc":"2.0","id":null,"error":{…"Message too large: 1 MiB at most"}}
DIFFERS session 12: … connections 0 and 0, stdout 5874 and 5842 bytes …
DIFFERS session 14: … connections 28 and 28, stdout 7308384 and 7308386 bytes …
DIFFERS session 24: … connections 20 and 20, stdout 1832103 and 1832068 bytes …
25 sessions, 2003 lines and the syncs: 429 connections, 1324 frames, 647 errors, 41 too large, 229 list_changed, 166 updates in a burst
blank lines it took to wake them: Swift 0, the other 0
6 mismatches
```

- Neither helper needed a blank line to wake it: the hang does not show.
- In all six sessions only stdout differs (sockets, exits and cuts agree). In
  the three lines the harness printed, a line too long gets its id from the
  Swift of `2291730` and `null` from the final Swift. That would fit
  `dda31b4` ("a line both too long and broken gives `null`") and the new
  64 KiB limit on such an id, both newer than `2291730` — **not confirmed**:
  the offending lines were not looked at, and sessions 12, 14 and 24 printed
  only sizes. Someone should confirm each is one of those two intended
  changes; in session 14 the final helper wrote 2 bytes more, not fewer.
- Not run: the comparison against the Swift of `3f6bfc16` that `mcp-hang.md`
  describes (the pin no longer names it), `mcp rust 300 21`, `host rust 300 22`,
  and the desktop `BrowserBridgeTest` and `AgentRotationTest` (not asked here).

## 6. Blood `vulti-mcp` (Mac quiet, load 1.5 to 4)

With the Blood programs as built by `harness/helpers/build.sh` (a copy of
`OUT2` taken before the Swift helpers were put in), `APPS_COMMIT` = `22917303`.

| Command | Result |
|---|---|
| `mcp update 150 82` | exit 0. `150 sessions, 10667 lines and the syncs: 2229 connections, 7288 frames, 3283 errors, 189 too large, 1303 list_changed, 781 updates in a burst`; `blank lines it took to wake them: Swift 0, the other 0`; `0 mismatches` |
| `mcp swap 60 92` | exit 0. `60 sessions, 4152 lines and the syncs: 1006 connections, 3322 frames, 1031 errors, 75 too large, 574 list_changed, 380 updates in a burst`; `0 mismatches` |
| `harness/helpers/build.sh S/OUT3 agents` | exit 0 (`built ssh_agent`, `built agent`). Built only: the `ssh` and `agent` comparison programs were not run |
| `relay_wipe ssh` | exit 0. `a private key sent to the SSH agent: 0 after`; `0 wrong` |

## Did not run

- The deletion branch: no branch name was given.
- Anything in Xcode, a signed build, a simulator, a device, the real apps.
- Tailcat and iroh tests (left out by the scripts).
- The rest of the whole run after the failing agent check, on and off.
- The whole run with the switch off a second time.
- From 5: `mcp rust`, `host rust`, the two desktop test classes.

## Left on the Mac

Worktrees `agent-verify` (`6505d9a`, with `target/` and the jna jar) and
`mcp-hang-verify` (`8261e5a`), both clean and detached, for the next run;
build output under `vulti-blood/target/m-verify`; logs in `S`.
